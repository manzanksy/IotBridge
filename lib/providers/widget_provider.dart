import 'package:material_ui/material_ui.dart';

import '../models/widget_config.dart';
import '../models/connection_config.dart';
import '../services/storage_service.dart';

/// Widget provider manages widget list and configurations
class WidgetProvider extends ChangeNotifier {
  final StorageService _storageService;

  List<WidgetConfig> _widgets = [];
  List<String> _widgetOrder = [];
  bool _isLoading = false;

  WidgetProvider({required this._storageService}) {
    _loadWidgets();
  }

  // ==================== Getters ====================

  List<WidgetConfig> get widgets => _widgets;
  bool get isLoading => _isLoading;
  int get widgetCount => _widgets.length;
  bool get isEmpty => _widgets.isEmpty;

  /// Get ordered widgets based on saved order
  List<WidgetConfig> get orderedWidgets {
    if (_widgetOrder.isEmpty) return _widgets;

    final Map<String, WidgetConfig> widgetMap = {
      for (var w in _widgets) w.id: w,
    };

    final List<WidgetConfig> ordered = [];

    // Add widgets in saved order
    for (final id in _widgetOrder) {
      if (widgetMap.containsKey(id)) {
        ordered.add(widgetMap[id]!);
        widgetMap.remove(id);
      }
    }

    // Add any remaining widgets not in order list
    ordered.addAll(widgetMap.values);

    return ordered;
  }

  // ==================== CRUD Operations ====================

  /// Add new widget
  Future<void> addWidget(WidgetConfig config) async {
    _widgets.add(config);
    _widgetOrder.add(config.id);
    await _saveWidgets();
    notifyListeners();
  }

  /// Update existing widget
  Future<void> updateWidget(WidgetConfig config) async {
    final index = _widgets.indexWhere((w) => w.id == config.id);
    if (index != -1) {
      _widgets[index] = config;
      await _saveWidgets();
      notifyListeners();
    }
  }

  /// Delete widget
  Future<void> deleteWidget(String id) async {
    _widgets.removeWhere((w) => w.id == id);
    _widgetOrder.remove(id);
    await _saveWidgets();
    notifyListeners();
  }

  /// Get widget by ID
  WidgetConfig? getWidget(String id) {
    try {
      return _widgets.firstWhere((w) => w.id == id);
    } catch (e) {
      return null;
    }
  }

  // ==================== Reordering ====================

  /// Reorder widgets (drag and drop)
  Future<void> reorderWidgets(int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }

    final orderedList = orderedWidgets;
    final widget = orderedList.removeAt(oldIndex);
    orderedList.insert(newIndex, widget);

    _widgetOrder = orderedList.map((w) => w.id).toList();
    await _storageService.saveWidgetOrder(_widgetOrder);
    notifyListeners();
  }

  // ==================== Filtering ====================

  /// Get widgets by type
  List<WidgetConfig> getWidgetsByType(WidgetType type) {
    return _widgets.where((w) => w.type == type).toList();
  }

  /// Get widgets by connection mode
  List<WidgetConfig> getWidgetsByMode(ConnectionMode mode) {
    return _widgets.where((w) => w.mode == mode).toList();
  }

  // ==================== Validation ====================

  /// Validate widget configuration
  String? validateWidget(WidgetConfig config) {
    // Check name
    if (config.name.trim().isEmpty) {
      return 'Widget name cannot be empty';
    }

    // Check WiFi-specific fields
    if (config.mode == ConnectionMode.wifi) {
      if (config.httpEndpoint == null || config.httpEndpoint!.trim().isEmpty) {
        return 'HTTP endpoint is required for WiFi widgets';
      }
      if (config.httpMethod == null || config.httpMethod!.trim().isEmpty) {
        return 'HTTP method is required for WiFi widgets';
      }
      if (!['GET', 'POST'].contains(config.httpMethod!.toUpperCase())) {
        return 'HTTP method must be GET or POST';
      }
    }

    // Check BLE-specific fields
    if (config.mode == ConnectionMode.ble) {
      if (config.bleCharacteristic == null ||
          config.bleCharacteristic!.trim().isEmpty) {
        return 'BLE characteristic is required for BLE widgets';
      }
    }

    // Check type-specific params
    if (config.type == WidgetType.slider) {
      final params = config.params;
      if (params == null ||
          !params.containsKey('min') ||
          !params.containsKey('max')) {
        return 'Slider widget requires min and max parameters';
      }
    }

    return null; // Valid
  }

  // ==================== Persistence ====================

  /// Load widgets from storage
  Future<void> _loadWidgets() async {
    _isLoading = true;
    notifyListeners();

    try {
      _widgets = await _storageService.loadWidgetConfigs();
      _widgetOrder = await _storageService.loadWidgetOrder();
    } catch (e) {
      // Handle error silently, start with empty list
      _widgets = [];
      _widgetOrder = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Save widgets to storage
  Future<void> _saveWidgets() async {
    await _storageService.saveWidgetConfigs(_widgets);
    await _storageService.saveWidgetOrder(_widgetOrder);
  }

  /// Reload widgets from storage
  Future<void> reload() async {
    await _loadWidgets();
  }

  /// Clear all widgets
  Future<void> clearAll() async {
    _widgets = [];
    _widgetOrder = [];
    await _storageService.clearWidgetConfigs();
    await _storageService.clearWidgetOrder();
    notifyListeners();
  }
}
