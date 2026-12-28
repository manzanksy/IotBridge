import 'dart:convert';

/// Sensor data model for monitoring widgets
class SensorData {
  final String widgetId;
  final DateTime timestamp;
  final double value;
  final String? unit;

  SensorData({
    required this.widgetId,
    required this.timestamp,
    required this.value,
    this.unit,
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'widgetId': widgetId,
      'timestamp': timestamp.toIso8601String(),
      'value': value,
      'unit': unit,
    };
  }

  /// Create from JSON
  factory SensorData.fromJson(Map<String, dynamic> json) {
    return SensorData(
      widgetId: json['widgetId'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      value: (json['value'] as num).toDouble(),
      unit: json['unit'] as String?,
    );
  }

  /// Convert to JSON string
  String toJsonString() => jsonEncode(toJson());

  /// Create from JSON string
  factory SensorData.fromJsonString(String jsonString) {
    return SensorData.fromJson(jsonDecode(jsonString) as Map<String, dynamic>);
  }

  /// Convert to database map (for sqflite)
  Map<String, dynamic> toDbMap() {
    return {
      'widget_id': widgetId,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'value': value,
      'unit': unit,
    };
  }

  /// Create from database map (from sqflite)
  factory SensorData.fromDbMap(Map<String, dynamic> map) {
    return SensorData(
      widgetId: map['widget_id'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      value: (map['value'] as num).toDouble(),
      unit: map['unit'] as String?,
    );
  }

  /// Create a copy with modified fields
  SensorData copyWith({
    String? widgetId,
    DateTime? timestamp,
    double? value,
    String? unit,
  }) {
    return SensorData(
      widgetId: widgetId ?? this.widgetId,
      timestamp: timestamp ?? this.timestamp,
      value: value ?? this.value,
      unit: unit ?? this.unit,
    );
  }

  /// Format value with unit for display
  String getFormattedValue() {
    if (unit != null) {
      return '${value.toStringAsFixed(1)}$unit';
    }
    return value.toStringAsFixed(1);
  }
}
