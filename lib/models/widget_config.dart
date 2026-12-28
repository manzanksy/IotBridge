import 'dart:convert';

import 'connection_config.dart'; // Import ConnectionMode from here

/// Widget types available in the app
enum WidgetType { button, slider, gauge, chart, pushbutton }

/// Widget configuration model
class WidgetConfig {
  final String id;
  final String name;
  final WidgetType type;
  final ConnectionMode mode;

  // WiFi-specific fields
  final String? httpEndpoint; // e.g., "/api/led"
  final String? httpMethod; // "GET" or "POST"

  // BLE-specific fields
  final String? bleCharacteristic; // UUID

  // Pin number for microcontroller
  final int? pinNumber; // e.g., 13, 2, 5

  // Pushbutton-specific fields
  final String? buttonLabel; // Custom label for pushbutton (default: "EXECUTE")
  final Map<String, dynamic>? customPayload; // Custom JSON payload for pushbutton

  // Widget-specific parameters
  final Map<String, dynamic>?
  params; // e.g., {"min": 0, "max": 100, "unit": "°C"}

  WidgetConfig({
    required this.id,
    required this.name,
    required this.type,
    required this.mode,
    this.httpEndpoint,
    this.httpMethod,
    this.bleCharacteristic,
    this.pinNumber,
    this.buttonLabel,
    this.customPayload,
    this.params,
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type.name,
      'mode': mode.name,
      'httpEndpoint': httpEndpoint,
      'httpMethod': httpMethod,
      'bleCharacteristic': bleCharacteristic,
      'pinNumber': pinNumber,
      'buttonLabel': buttonLabel,
      'customPayload': customPayload,
      'params': params,
    };
  }

  /// Create from JSON
  factory WidgetConfig.fromJson(Map<String, dynamic> json) {
    return WidgetConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      type: WidgetType.values.firstWhere((e) => e.name == json['type']),
      mode: ConnectionMode.values.firstWhere((e) => e.name == json['mode']),
      httpEndpoint: json['httpEndpoint'] as String?,
      httpMethod: json['httpMethod'] as String?,
      bleCharacteristic: json['bleCharacteristic'] as String?,
      pinNumber: json['pinNumber'] as int?,
      buttonLabel: json['buttonLabel'] as String?,
      customPayload: json['customPayload'] as Map<String, dynamic>?,
      params: json['params'] as Map<String, dynamic>?,
    );
  }

  /// Convert to JSON string
  String toJsonString() => jsonEncode(toJson());

  /// Create from JSON string
  factory WidgetConfig.fromJsonString(String jsonString) {
    return WidgetConfig.fromJson(
      jsonDecode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Create a copy with modified fields
  WidgetConfig copyWith({
    String? id,
    String? name,
    WidgetType? type,
    ConnectionMode? mode,
    String? httpEndpoint,
    String? httpMethod,
    String? bleCharacteristic,
    int? pinNumber,
    String? buttonLabel,
    Map<String, dynamic>? customPayload,
    Map<String, dynamic>? params,
  }) {
    return WidgetConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      mode: mode ?? this.mode,
      httpEndpoint: httpEndpoint ?? this.httpEndpoint,
      httpMethod: httpMethod ?? this.httpMethod,
      bleCharacteristic: bleCharacteristic ?? this.bleCharacteristic,
      pinNumber: pinNumber ?? this.pinNumber,
      buttonLabel: buttonLabel ?? this.buttonLabel,
      customPayload: customPayload ?? this.customPayload,
      params: params ?? this.params,
    );
  }
}
