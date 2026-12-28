/// Dual sensor data model untuk sensor dengan 2 output (DHT: temperature + humidity)
class DualSensorData {
  final String widgetId;
  final DateTime timestamp;
  final double value1;
  final double value2;
  final String? unit1;
  final String? unit2;
  final String? label1;
  final String? label2;

  DualSensorData({
    required this.widgetId,
    required this.timestamp,
    required this.value1,
    required this.value2,
    this.unit1,
    this.unit2,
    this.label1,
    this.label2,
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'widgetId': widgetId,
      'timestamp': timestamp.toIso8601String(),
      'value1': value1,
      'value2': value2,
      'unit1': unit1,
      'unit2': unit2,
      'label1': label1,
      'label2': label2,
    };
  }

  /// Create from JSON
  factory DualSensorData.fromJson(Map<String, dynamic> json) {
    return DualSensorData(
      widgetId: json['widgetId'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      value1: (json['value1'] as num).toDouble(),
      value2: (json['value2'] as num).toDouble(),
      unit1: json['unit1'] as String?,
      unit2: json['unit2'] as String?,
      label1: json['label1'] as String?,
      label2: json['label2'] as String?,
    );
  }

  /// Convert to database map (for sqflite)
  Map<String, dynamic> toDbMap() {
    return {
      'widget_id': widgetId,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'value1': value1,
      'value2': value2,
      'unit1': unit1,
      'unit2': unit2,
      'label1': label1,
      'label2': label2,
    };
  }

  /// Create from database map (from sqflite)
  factory DualSensorData.fromDbMap(Map<String, dynamic> map) {
    return DualSensorData(
      widgetId: map['widget_id'] as String,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
      value1: (map['value1'] as num).toDouble(),
      value2: (map['value2'] as num).toDouble(),
      unit1: map['unit1'] as String?,
      unit2: map['unit2'] as String?,
      label1: map['label1'] as String?,
      label2: map['label2'] as String?,
    );
  }
}
