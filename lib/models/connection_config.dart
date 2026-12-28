import 'dart:convert';

/// Connection mode enum
enum ConnectionMode { wifi, ble, classicBT }

/// Connection configuration model
class ConnectionConfig {
  final ConnectionMode mode;

  // WiFi connection details
  final String? wifiIP;
  final String? wifiHostname;

  // BLE connection details
  final String? bleDeviceId;
  final String? bleDeviceName;

  ConnectionConfig({
    required this.mode,
    this.wifiIP,
    this.wifiHostname,
    this.bleDeviceId,
    this.bleDeviceName,
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'mode': mode.name,
      'wifiIP': wifiIP,
      'wifiHostname': wifiHostname,
      'bleDeviceId': bleDeviceId,
      'bleDeviceName': bleDeviceName,
    };
  }

  /// Create from JSON
  factory ConnectionConfig.fromJson(Map<String, dynamic> json) {
    return ConnectionConfig(
      mode: ConnectionMode.values.firstWhere((e) => e.name == json['mode']),
      wifiIP: json['wifiIP'] as String?,
      wifiHostname: json['wifiHostname'] as String?,
      bleDeviceId: json['bleDeviceId'] as String?,
      bleDeviceName: json['bleDeviceName'] as String?,
    );
  }

  /// Convert to JSON string
  String toJsonString() => jsonEncode(toJson());

  /// Create from JSON string
  factory ConnectionConfig.fromJsonString(String jsonString) {
    return ConnectionConfig.fromJson(
      jsonDecode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Create a copy with modified fields
  ConnectionConfig copyWith({
    ConnectionMode? mode,
    String? wifiIP,
    String? wifiHostname,
    String? bleDeviceId,
    String? bleDeviceName,
  }) {
    return ConnectionConfig(
      mode: mode ?? this.mode,
      wifiIP: wifiIP ?? this.wifiIP,
      wifiHostname: wifiHostname ?? this.wifiHostname,
      bleDeviceId: bleDeviceId ?? this.bleDeviceId,
      bleDeviceName: bleDeviceName ?? this.bleDeviceName,
    );
  }

  /// Get display name for connection
  String getDisplayName() {
    if (mode == ConnectionMode.wifi) {
      return wifiHostname ?? wifiIP ?? 'Unknown';
    } else {
      return bleDeviceName ?? bleDeviceId ?? 'Unknown';
    }
  }
}
