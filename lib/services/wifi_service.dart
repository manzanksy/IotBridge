import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:multicast_dns/multicast_dns.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:wifi_iot/wifi_iot.dart';

/// Device info from mDNS discovery
class DeviceInfo {
  final String ip;
  final String? hostname;
  final int? port;
  final bool isAP; // Flag untuk WiFi AP yang di-scan

  DeviceInfo({
    required this.ip,
    this.hostname,
    this.port,
    this.isAP = false,
  });

  String get displayName => hostname ?? ip;
}

/// WiFi service for HTTP communication and device discovery
class WiFiService {
  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 5);
  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 1);

  String? _baseUrl;

  WiFiService({http.Client? client}) : _client = client ?? http.Client();

  /// Set base URL (IP address of connected device)
  void setBaseUrl(String ip, {int port = 80}) {
    _baseUrl = 'http://$ip:$port';
  }

  /// Get current base URL
  String? get baseUrl => _baseUrl;

  /// Check if connected
  bool get isConnected => _baseUrl != null;

  // ==================== Device Discovery ====================

  /// Scan WiFi networks (AP list) - Android only
  /// Returns list of available WiFi networks
  Future<List<Map<String, dynamic>>> scanWiFiNetworks() async {
    final List<Map<String, dynamic>> networks = [];

    try {
      final info = NetworkInfo();

      // Get current WiFi info
      final wifiName = await info.getWifiName(); // Current SSID
      final wifiIP = await info.getWifiIP();     // Current IP

      // Note: Android tidak izinkan app scan WiFi list langsung karena privacy
      // Workaround: return current connected WiFi info + suggest manual input

      if (wifiName != null && wifiIP != null) {
        networks.add({
          'ssid': wifiName.replaceAll('"', ''), // Remove quotes
          'ip': wifiIP,
          'connected': true,
        });
      }

      // Suggest common IoT device IPs in current subnet
      if (wifiIP != null) {
        final subnet = wifiIP.substring(0, wifiIP.lastIndexOf('.'));
        networks.add({
          'ssid': 'IoTBridge Device (Suggested)',
          'ip': '$subnet.1',
          'connected': false,
          'suggested': true,
        });
      }

    } catch (e) {
      debugPrint('[WiFiService] Error scanning WiFi: $e');
    }

    return networks;
  }

  /// Scan local network for devices using mDNS
  Future<List<DeviceInfo>> scanDevices({
    Duration timeout = const Duration(seconds: 5),
    String serviceType = '_http._tcp',
  }) async {
    final List<DeviceInfo> devices = [];
    final MDnsClient client = MDnsClient();

    try {
      await client.start();

      await for (final PtrResourceRecord ptr
          in client
              .lookup<PtrResourceRecord>(
                ResourceRecordQuery.serverPointer(serviceType),
              )
              .timeout(timeout)) {
        // Query for SRV and A records
        await for (final SrvResourceRecord srv
            in client
                .lookup<SrvResourceRecord>(
                  ResourceRecordQuery.service(ptr.domainName),
                )
                .timeout(const Duration(seconds: 2))) {
          // Get IP address
          await for (final IPAddressResourceRecord ip
              in client
                  .lookup<IPAddressResourceRecord>(
                    ResourceRecordQuery.addressIPv4(srv.target),
                  )
                  .timeout(const Duration(seconds: 2))) {
            devices.add(
              DeviceInfo(
                ip: ip.address.address,
                hostname: srv.target,
                port: srv.port,
              ),
            );
          }
        }
      }
    } catch (e) {
      // Timeout or error during scan
    } finally {
      client.stop();
    }

    return devices;
  }

  // ==================== HTTP Requests ====================

  /// Send GET request with retry logic
  Future<Map<String, dynamic>> sendGet(
    String endpoint, {
    Map<String, String>? headers,
  }) async {
    if (_baseUrl == null) {
      throw Exception('Not connected. Call setBaseUrl first.');
    }

    final url = '$_baseUrl$endpoint';
    return await _retryRequest(() async {
      final response = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(_timeout);

      return _handleResponse(response);
    });
  }

  /// Send POST request with retry logic
  Future<Map<String, dynamic>> sendPost(
    String endpoint,
    Map<String, dynamic> data, {
    Map<String, String>? headers,
  }) async {
    if (_baseUrl == null) {
      throw Exception('Not connected. Call setBaseUrl first.');
    }

    final url = '$_baseUrl$endpoint';
    return await _retryRequest(() async {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json', ...?headers},
            body: jsonEncode(data),
          )
          .timeout(_timeout);

      return _handleResponse(response);
    });
  }

  /// Send custom payload for pushbutton widget
  /// Similar to sendPost but explicit naming for pushbutton use case
  Future<Map<String, dynamic>> sendCustomPayload(
    String endpoint,
    Map<String, dynamic> payload,
  ) async {
    if (_baseUrl == null) {
      throw Exception('Not connected. Call setBaseUrl first.');
    }

    final url = '$_baseUrl$endpoint';
    return await _retryRequest(() async {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(_timeout);

      return _handleResponse(response);
    });
  }

  /// Test connection to device
  Future<bool> testConnection({String testEndpoint = '/'}) async {
    try {
      await sendGet(testEndpoint);
      return true;
    } catch (e) {
      return false;
    }
  }

  // ==================== Helper Methods ====================

  /// Retry request on failure
  Future<Map<String, dynamic>> _retryRequest(
    Future<Map<String, dynamic>> Function() request,
  ) async {
    int attempts = 0;
    Exception? lastException;

    while (attempts < _maxRetries) {
      try {
        return await request();
      } on SocketException catch (e) {
        lastException = e;
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      } on TimeoutException catch (e) {
        lastException = Exception('Request timeout: ${e.message}');
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      } on http.ClientException catch (e) {
        lastException = Exception('HTTP client error: ${e.message}');
        attempts++;
        if (attempts < _maxRetries) {
          await Future.delayed(_retryDelay);
        }
      } catch (e) {
        // Non-retryable error
        rethrow;
      }
    }

    throw lastException ??
        Exception('Request failed after $_maxRetries attempts');
  }

  /// Handle HTTP response
  Map<String, dynamic> _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (e) {
        // Response is not JSON, return status in map
        return {
          'status': 'ok',
          'statusCode': response.statusCode,
          'body': response.body,
        };
      }
    } else {
      throw Exception(
        'HTTP ${response.statusCode}: ${response.reasonPhrase ?? 'Unknown error'}',
      );
    }
  }

  // ==================== Cleanup ====================

  /// Disconnect and clear base URL
  void disconnect() {
    _baseUrl = null;
  }

  // ==================== WiFi Connection ====================

  /// Connect to WiFi network (Android 10+)
  /// Uses WiFi Suggestion API for user approval
  Future<bool> connectToWiFi({
    required String ssid,
    String? password,
  }) async {
    try {
      // Check if WiFi is enabled
      final isEnabled = await WiFiForIoTPlugin.isEnabled();
      if (!isEnabled) {
        throw Exception('WiFi tidak aktif. Nyalakan WiFi terlebih dahulu.');
      }

      // Connect to WiFi
      bool connected = false;

      if (password != null && password.isNotEmpty) {
        // Connect to secured network
        connected = await WiFiForIoTPlugin.connect(
          ssid,
          password: password,
          security: NetworkSecurity.WPA,
          withInternet: false, // Allow connection without internet
        );
      } else {
        // Connect to open network
        connected = await WiFiForIoTPlugin.connect(
          ssid,
          security: NetworkSecurity.NONE,
          withInternet: false,
        );
      }

      if (connected) {
        // Wait for connection to establish
        await Future.delayed(const Duration(seconds: 2));

        // Verify connection
        final currentSSID = await WiFiForIoTPlugin.getSSID();
        return currentSSID == ssid;
      }

      return false;
    } catch (e) {
      throw Exception('Gagal connect WiFi: $e');
    }
  }

  /// Get current WiFi SSID
  Future<String?> getCurrentSSID() async {
    try {
      return await WiFiForIoTPlugin.getSSID();
    } catch (e) {
      return null;
    }
  }

  /// Disconnect from current WiFi
  Future<void> disconnectWiFi() async {
    try {
      await WiFiForIoTPlugin.disconnect();
    } catch (e) {
      // Ignore disconnect errors
    }
  }

  /// Dispose resources
  void dispose() {
    _client.close();
    _baseUrl = null;
  }
}
