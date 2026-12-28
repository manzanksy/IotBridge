import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/widget_config.dart';
import '../models/connection_config.dart';

/// Storage service for persisting app data using SharedPreferences
class StorageService {
  static const String _keyWidgetConfigs = 'widget_configs';
  static const String _keyConnectionConfig = 'connection_config';
  static const String _keyWidgetOrder = 'widget_order';
  static const String _keyModePreference = 'mode_preference';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  /// Initialize storage service
  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // ==================== Widget Configs ====================

  /// Save widget configs
  Future<bool> saveWidgetConfigs(List<WidgetConfig> configs) async {
    try {
      final jsonList = configs.map((c) => c.toJson()).toList();
      final jsonString = jsonEncode(jsonList);
      return await _prefs.setString(_keyWidgetConfigs, jsonString);
    } catch (e) {
      return false;
    }
  }

  /// Load widget configs
  Future<List<WidgetConfig>> loadWidgetConfigs() async {
    try {
      final jsonString = _prefs.getString(_keyWidgetConfigs);
      if (jsonString == null) return [];

      final List<dynamic> jsonList = jsonDecode(jsonString);
      return jsonList
          .map((json) => WidgetConfig.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Clear all widget configs
  Future<bool> clearWidgetConfigs() async {
    return await _prefs.remove(_keyWidgetConfigs);
  }

  // ==================== Connection Config ====================

  /// Save connection config
  Future<bool> saveConnectionConfig(ConnectionConfig config) async {
    try {
      final jsonString = config.toJsonString();
      return await _prefs.setString(_keyConnectionConfig, jsonString);
    } catch (e) {
      return false;
    }
  }

  /// Load connection config
  Future<ConnectionConfig?> loadConnectionConfig() async {
    try {
      final jsonString = _prefs.getString(_keyConnectionConfig);
      if (jsonString == null) return null;

      return ConnectionConfig.fromJsonString(jsonString);
    } catch (e) {
      return null;
    }
  }

  /// Clear connection config
  Future<bool> clearConnectionConfig() async {
    return await _prefs.remove(_keyConnectionConfig);
  }

  // ==================== Widget Order ====================

  /// Save widget order (list of widget IDs)
  Future<bool> saveWidgetOrder(List<String> widgetIds) async {
    try {
      return await _prefs.setStringList(_keyWidgetOrder, widgetIds);
    } catch (e) {
      return false;
    }
  }

  /// Load widget order
  Future<List<String>> loadWidgetOrder() async {
    try {
      return _prefs.getStringList(_keyWidgetOrder) ?? [];
    } catch (e) {
      return [];
    }
  }

  /// Clear widget order
  Future<bool> clearWidgetOrder() async {
    return await _prefs.remove(_keyWidgetOrder);
  }

  // ==================== Mode Preference ====================

  /// Save connection mode preference
  Future<bool> saveModePreference(ConnectionMode mode) async {
    try {
      return await _prefs.setString(_keyModePreference, mode.name);
    } catch (e) {
      return false;
    }
  }

  /// Load connection mode preference
  Future<ConnectionMode?> getModePreference() async {
    try {
      final modeName = _prefs.getString(_keyModePreference);
      if (modeName == null) return null;

      return ConnectionMode.values.firstWhere(
        (e) => e.name == modeName,
        orElse: () => ConnectionMode.ble,
      );
    } catch (e) {
      return null;
    }
  }

  // ==================== Clear All ====================

  /// Clear all stored data
  Future<bool> clearAll() async {
    try {
      await clearWidgetConfigs();
      await clearConnectionConfig();
      await clearWidgetOrder();
      return true;
    } catch (e) {
      return false;
    }
  }
}
