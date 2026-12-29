import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/connection_provider.dart';
import '../providers/data_provider.dart';
import '../providers/widget_provider.dart';
import '../models/widget_config.dart';
import '../models/connection_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/glass_card.dart';
import '../widgets/common/custom_button.dart';
import '../widgets/common/animated_button.dart';

/// Widget configuration screen for adding/editing widgets
class WidgetConfigScreen extends StatefulWidget {
  final WidgetConfig? editConfig;

  const WidgetConfigScreen({super.key, this.editConfig});

  @override
  State<WidgetConfigScreen> createState() => _WidgetConfigScreenState();
}

class _WidgetConfigScreenState extends State<WidgetConfigScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  final _endpointController = TextEditingController();
  final _characteristicController = TextEditingController();
  final _minController = TextEditingController(text: '0');
  final _maxController = TextEditingController(text: '100');
  final _unitController = TextEditingController();
  final _onCommandController = TextEditingController(text: '1');
  final _offCommandController = TextEditingController(text: '0');
  final _buttonLabelController = TextEditingController(text: 'PUSH');
  final _customPayloadController = TextEditingController();
  final _releasePayloadController = TextEditingController();

  WidgetType _selectedType = WidgetType.button;
  String _httpMethod = 'POST';
  String? _selectedCharacteristic;
  List<String> _availableCharacteristics = [];
  bool _isLoadingCharacteristics = false;
  ConnectionMode? _selectedMode; // User-selected mode override

  // Auto-detect dual value
  bool _isTesting = false;
  bool _isSaving = false;
  bool? _isDualValue;
  String? _detectedMetric1;
  String? _detectedMetric2;
  String _testResultMessage = '';

  @override
  void initState() {
    super.initState();

    // Load edit config if editing
    if (widget.editConfig != null) {
      final config = widget.editConfig!;
      _nameController.text = config.name;
      _selectedType = config.type;
      _selectedMode = config.mode; // Load saved mode

      // Load pin number
      if (config.pinNumber != null) {
        _pinController.text = config.pinNumber.toString();
      }

      if (config.mode == ConnectionMode.wifi) {
        _endpointController.text = config.httpEndpoint ?? '';
        _httpMethod = config.httpMethod ?? 'POST';
      } else {
        // BLE or Classic BT
        _selectedCharacteristic = config.bleCharacteristic;
        _characteristicController.text = config.bleCharacteristic ?? '';
      }

      // Load params
      if (config.params != null) {
        _minController.text = config.params!['min']?.toString() ?? '0';
        _maxController.text = config.params!['max']?.toString() ?? '100';
        _unitController.text = config.params!['unit']?.toString() ?? '';
      }

      // Load pushbutton fields
      if (config.type == WidgetType.pushbutton) {
        _buttonLabelController.text = config.buttonLabel ?? 'PUSH';
        if (config.customPayload != null) {
          _customPayloadController.text = jsonEncode(config.customPayload);
        }
        final release = config.params?['releasePayload'];
        if (release is Map) {
          _releasePayloadController.text = jsonEncode(release);
        }
      }
    } else {
      // New widget - set default endpoint for WiFi mode from auto-detected
      final connectionProvider = context.read<ConnectionProvider>();
      if (connectionProvider.mode == ConnectionMode.wifi) {
        // Use auto-detected endpoints based on widget type
        if (_selectedType == WidgetType.button ||
            _selectedType == WidgetType.pushbutton ||
            _selectedType == WidgetType.slider) {
          _endpointController.text = connectionProvider.controlEndpoint;
          _httpMethod = 'POST';
        } else {
          // Gauge or Chart
          _endpointController.text = connectionProvider.sensorEndpoint;
          _httpMethod = 'GET';
        }
      }
    }

    // Load BLE characteristics if BLE mode
    _loadBLECharacteristics();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pinController.dispose();
    _endpointController.dispose();
    _characteristicController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _unitController.dispose();
    _onCommandController.dispose();
    _offCommandController.dispose();
    _buttonLabelController.dispose();
    _customPayloadController.dispose();
    _releasePayloadController.dispose();
    super.dispose();
  }

  Future<void> _loadBLECharacteristics() async {
    final connectionProvider = context.read<ConnectionProvider>();

    // Only load characteristics for BLE, not Classic BT
    if (connectionProvider.mode == ConnectionMode.ble &&
        connectionProvider.isConnected) {
      setState(() {
        _isLoadingCharacteristics = true;
      });

      try {
        final services =
            connectionProvider.lastConfig!.mode == ConnectionMode.ble
            ? _getBLECharacteristics()
            : <String>[];

        setState(() {
          _availableCharacteristics = (services as List).cast<String>();
          _isLoadingCharacteristics = false;
        });
      } catch (e) {
        setState(() {
          _isLoadingCharacteristics = false;
        });
      }
    }
  }

  Future<List<String>> _getBLECharacteristics() async {
    // Return empty list for now, actual implementation would call BLEService
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final connectionProvider = context.watch<ConnectionProvider>();
    final isConnected = connectionProvider.isConnected;
    final mode = _selectedMode ?? connectionProvider.mode; // Use selected or provider mode

    // Debug: Log connection state
    debugPrint('[WidgetConfigScreen] isConnected: $isConnected, state: ${connectionProvider.state}, mode: $mode');

    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.editConfig == null ? 'Tambah Widget' : 'Edit Widget',
          style: AppTypography.headingMedium,
        ),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Connection status warning
                if (!isConnected)
                  _buildWarningCard('Belum terkoneksi ke perangkat'),

                const SizedBox(height: 20),

                // Widget type selector
                _buildWidgetTypeSelector(),

                const SizedBox(height: 24),

                // Form fields with animation
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  switchInCurve: Curves.easeInOut,
                  switchOutCurve: Curves.easeInOut,
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.0, 0.3),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: GlassCard(
                    key: ValueKey(_selectedType),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      // Widget name
                      _buildTextField(
                        controller: _nameController,
                        label: 'Nama Widget',
                        hint: 'e.g., Living Room Light',
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Nama harus diisi';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Pin number (optional)
                      _buildTextField(
                        controller: _pinController,
                        label: 'Nomor Pin (Opsional)',
                        hint: 'e.g., 13, 2, 5',
                        validator: (value) {
                          if (value != null && value.trim().isNotEmpty) {
                            final pin = int.tryParse(value.trim());
                            if (pin == null || pin < 1 || pin > 99) {
                              return 'Invalid pin (1-99)';
                            }
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Connection mode selector (for Bluetooth only)
                      if (connectionProvider.mode == ConnectionMode.ble ||
                          connectionProvider.mode == ConnectionMode.classicBT)
                        ...[
                          _buildBluetoothModeSelector(),
                          const SizedBox(height: 20),
                        ]
                      else
                        ...[
                          // Connection mode display (WiFi)
                          _buildInfoField(
                            'Connection Mode',
                            'WiFi',
                            icon: Icons.wifi,
                          ),
                          const SizedBox(height: 20),
                        ],

                      // WiFi or BLE specific fields
                      if (mode == ConnectionMode.wifi) ...[
                        _buildTextField(
                          controller: _endpointController,
                          label: 'HTTP Endpoint',
                          hint: '/api/led',
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Endpoint harus diisi';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        _buildHttpMethodSelector(),
                      ] else ...[
                        _buildCharacteristicField(mode),
                      ],

                      const SizedBox(height: 20),

                      // Type-specific params
                      ..._buildTypeSpecificFields(),
                    ],
                  ),
                ),
                ),

                const SizedBox(height: 24),

                // Buttons section with animated layout
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Test connection button (only for monitor widgets) with animation
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      switchInCurve: Curves.easeInOut,
                      switchOutCurve: Curves.easeInOut,
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.0, -0.3),
                              end: Offset.zero,
                            ).animate(animation),
                            child: SizeTransition(
                              sizeFactor: animation,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: (_selectedType == WidgetType.gauge || _selectedType == WidgetType.chart)
                          ? Column(
                              key: const ValueKey('test_button_section'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedButton(
                                  onPressed: isConnected && !_isTesting ? _testConnection : null,
                                  child: CustomButton.withGradient(
                                    label: 'Test Koneksi & Deteksi Sensor',
                                    icon: Icons.science,
                                    isLoading: _isTesting,
                                    onPressed: () {}, // Dummy handler, AnimatedButton intercepts
                                  ),
                                ),
                                if (_testResultMessage.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: _isDualValue == null
                                          ? AppColors.accentRed.withValues(alpha: 0.1)
                                          : AppColors.accentGreen.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: _isDualValue == null
                                            ? AppColors.accentRed.withValues(alpha: 0.3)
                                            : AppColors.accentGreen.withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Text(
                                      _testResultMessage,
                                      style: AppTypography.bodySmall.copyWith(
                                        color: _isDualValue == null
                                            ? AppColors.accentRed
                                            : AppColors.accentGreen,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                              ],
                            )
                          : const SizedBox.shrink(key: ValueKey('empty_test_section')),
                    ),

                    // Save button
                    AnimatedButton(
                      onPressed: isConnected && !_isSaving ? _saveWidget : null,
                      child: CustomButton.withGradient(
                        label: widget.editConfig == null
                            ? 'Tambah Widget'
                            : 'Simpan Perubahan',
                        icon: Icons.check,
                        isLoading: _isSaving,
                        onPressed: () {}, // Dummy handler, AnimatedButton intercepts
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWarningCard(String message) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.accentGold,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.accentGold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWidgetTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tipe Widget',
          style: AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildTypeCard(
                type: WidgetType.button,
                icon: Icons.power_settings_new,
                label: 'Button',
              ),
              const SizedBox(width: 12),
              _buildTypeCard(
                type: WidgetType.pushbutton,
                icon: Icons.touch_app,
                label: 'Pushbutton',
              ),
              const SizedBox(width: 12),
              _buildTypeCard(
                type: WidgetType.slider,
                icon: Icons.tune,
                label: 'Slider',
              ),
              const SizedBox(width: 12),
              _buildTypeCard(
                type: WidgetType.gauge,
                icon: Icons.show_chart,
                label: 'Monitor',
                subtitle: 'Gauge + Chart',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTypeCard({
    required WidgetType type,
    required IconData icon,
    required String label,
    String? subtitle,
  }) {
    final isSelected = _selectedType == type;

    return _AnimatedTypeCard(
      type: type,
      icon: icon,
      label: label,
      subtitle: subtitle,
      isSelected: isSelected,
      onTap: () {
        setState(() {
          _selectedType = type;

          // Auto-update endpoint based on widget type (control vs monitor)
          final connectionProvider = context.read<ConnectionProvider>();
          if (connectionProvider.mode == ConnectionMode.wifi) {
            if (type == WidgetType.button ||
                type == WidgetType.pushbutton ||
                type == WidgetType.slider) {
              _endpointController.text = connectionProvider.controlEndpoint;
              _httpMethod = 'POST';
            } else {
              // Gauge or Chart
              _endpointController.text = connectionProvider.sensorEndpoint;
              _httpMethod = 'GET';
            }
          }
        });
      },
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    String? Function(String?)? validator,
    int? maxLines,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: AppTypography.bodyLarge,
          maxLines: maxLines ?? 1,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTypography.bodyLarge.copyWith(
              color: AppColors.textTertiary,
            ),
            filled: true,
            fillColor: AppColors.cardBackgroundLight,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildInfoField(String label, String value, {IconData? icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.cardBackgroundLight.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: AppColors.primaryPurple),
                const SizedBox(width: 8),
              ],
              Text(value, style: AppTypography.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBluetoothModeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bluetooth Mode',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildModeButton(
                'Classic BT',
                ConnectionMode.classicBT,
                Icons.bluetooth,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildModeButton(
                'Bluetooth LE',
                ConnectionMode.ble,
                Icons.bluetooth_connected,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildModeButton(String label, ConnectionMode mode, IconData icon) {
    final connectionProvider = context.read<ConnectionProvider>();
    final currentMode = _selectedMode ?? connectionProvider.mode;
    final isSelected = currentMode == mode;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedMode = mode;

          // Auto-fill endpoint for WiFi mode
          if (mode == ConnectionMode.wifi && _endpointController.text.isEmpty) {
            _endpointController.text = '/control';
            _httpMethod = 'POST';
          }

          // Clear characteristic when switching to/from BT modes
          if (mode == ConnectionMode.ble || mode == ConnectionMode.classicBT) {
            _characteristicController.clear();
            _selectedCharacteristic = null;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryPurple : AppColors.cardBackgroundLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.transparent : AppColors.borderWhite,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHttpMethodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HTTP Method',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _buildMethodButton('GET')),
            const SizedBox(width: 12),
            Expanded(child: _buildMethodButton('POST')),
          ],
        ),
      ],
    );
  }

  Widget _buildMethodButton(String method) {
    final isSelected = _httpMethod == method;

    return GestureDetector(
      onTap: () {
        setState(() {
          _httpMethod = method;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryPurple : AppColors.cardBackgroundLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.transparent : AppColors.borderWhite,
            width: 1,
          ),
        ),
        child: Text(
          method,
          textAlign: TextAlign.center,
          style: AppTypography.bodyLarge.copyWith(
            color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildCharacteristicField(ConnectionMode mode) {
    final isClassicBT = mode == ConnectionMode.classicBT;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isClassicBT ? 'Identifier Perintah (Opsional)' : 'UUID Karakteristik BLE',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        if (isClassicBT)
          Text(
            'Classic Bluetooth tidak perlu UUID. Kosongkan saja.',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        const SizedBox(height: 8),
        if (_isLoadingCharacteristics)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppColors.primaryPurple,
                ),
              ),
            ),
          )
        else if (_availableCharacteristics.isNotEmpty && !isClassicBT)
          DropdownButtonFormField<String>(
            initialValue: _selectedCharacteristic,
            style: AppTypography.bodyLarge,
            dropdownColor: AppColors.cardBackground,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.cardBackgroundLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            items: _availableCharacteristics.map((uuid) {
              return DropdownMenuItem(
                value: uuid,
                child: Text(
                  uuid,
                  style: AppTypography.bodyLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedCharacteristic = value;
                _characteristicController.text = value ?? '';
              });
            },
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Characteristic is required';
              }
              return null;
            },
          )
        else
          TextFormField(
            controller: _characteristicController,
            style: AppTypography.bodyLarge,
            decoration: InputDecoration(
              hintText: isClassicBT
                  ? 'Kosongkan untuk Serial Port'
                  : 'Masukkan UUID manual',
              hintStyle: AppTypography.bodyLarge.copyWith(
                color: AppColors.textTertiary,
              ),
              filled: true,
              fillColor: AppColors.cardBackgroundLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            validator: (value) {
              // Classic BT tidak perlu UUID
              if (isClassicBT) {
                return null; // Always valid
              }
              // BLE wajib UUID
              if (value == null || value.trim().isEmpty) {
                return 'Characteristic is required';
              }
              return null;
            },
          ),
      ],
    );
  }

  List<Widget> _buildTypeSpecificFields() {
    switch (_selectedType) {
      case WidgetType.button:
        return [
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _onCommandController,
                  label: 'Perintah ON',
                  hint: '1',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _offCommandController,
                  label: 'Perintah OFF',
                  hint: '0',
                ),
              ),
            ],
          ),
        ];
      case WidgetType.pushbutton:
        return [
          _buildTextField(
            controller: _buttonLabelController,
            label: 'Label Tombol',
            hint: 'PUSH',
          ),
          const SizedBox(height: 20),
          _buildTextField(
            controller: _customPayloadController,
            label: 'Custom Payload (JSON) - opsional',
            hint: '{"state": "on"}',
            maxLines: 4,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return null; // Opsional - kosong = default {"state": "on"}
              }
              try {
                jsonDecode(value.trim());
              } catch (e) {
                return 'Invalid JSON format';
              }
              return null;
            },
          ),
          const SizedBox(height: 20),
          _buildTextField(
            controller: _releasePayloadController,
            label: 'Release Payload (JSON) - opsional',
            hint: '{"value": 0}',
            maxLines: 4,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return null; // Kosong = otomatis value:0 / state:"off"
              }
              try {
                jsonDecode(value.trim());
              } catch (e) {
                return 'Invalid JSON format';
              }
              return null;
            },
          ),
        ];
      case WidgetType.slider:
        return [
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _minController,
                  label: 'Nilai Minimum',
                  hint: '0',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Required';
                    }
                    if (double.tryParse(value) == null) {
                      return 'Invalid number';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _maxController,
                  label: 'Nilai Maksimum',
                  hint: '100',
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Required';
                    }
                    if (double.tryParse(value) == null) {
                      return 'Invalid number';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
        ];

      case WidgetType.gauge:
      case WidgetType.chart:
        return [
          _buildTextField(
            controller: _unitController,
            label: 'Unit',
            hint: 'e.g., °C, %, rpm',
          ),
        ];
    }
  }

  /// Ambil payload JSON terbaru dari Classic BT. Stream-nya broadcast
  /// (tidak simpan history), jadi pakai payload terakhir yang sudah
  /// ditangkap service; baru fallback menunggu stream kalau belum ada.
  Future<Map<String, dynamic>?> _probeClassicBTPayload(
    ConnectionProvider connectionProvider,
  ) async {
    final cached = connectionProvider.classicBTLastJsonPayload;
    if (cached != null) return cached;

    try {
      final message = await connectionProvider.classicBTLineStream
          .map((m) => m.trim())
          .where((m) => m.startsWith('{') && m.endsWith('}'))
          .first
          .timeout(const Duration(seconds: 6));

      return jsonDecode(message) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[WidgetConfigScreen] Probe Classic BT gagal: $e');
      return null;
    }
  }

  /// Tunggu satu payload JSON dari characteristic BLE (timeout 6 detik)
  Future<Map<String, dynamic>?> _probeBLEPayload(
    ConnectionProvider connectionProvider,
    String characteristic,
  ) async {
    try {
      final json = await connectionProvider
          .bleJsonStream(characteristic)
          .first
          .timeout(const Duration(seconds: 6));

      return json;
    } catch (e) {
      debugPrint('[WidgetConfigScreen] Probe BLE gagal: $e');
      return null;
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _testResultMessage = '';
      _isDualValue = null;
    });

    try {
      final connectionProvider = context.read<ConnectionProvider>();
      final mode = _selectedMode ?? connectionProvider.mode;

      if (mode == ConnectionMode.wifi) {
        // Test WiFi endpoint
        final endpoint = _endpointController.text.trim();
        if (endpoint.isEmpty) {
          throw Exception('Endpoint tidak boleh kosong');
        }

        // Probe payload asli dari endpoint
        final payload = await connectionProvider.fetchSensorOnce(endpoint);
        debugPrint('[WidgetConfigScreen] WiFi Probe result: $payload');

        if (DataProvider.isDualPayload(payload)) {
          _isDualValue = true;
          final idKeys = payload.containsKey('suhu') && payload.containsKey('kelembapan');
          _detectedMetric1 = idKeys ? 'suhu' : 'temperature';
          _detectedMetric2 = idKeys ? 'kelembapan' : 'humidity';
          _testResultMessage = '✓ Terdeteksi: Sensor Dual Value\n'
              'Metrik 1: Suhu (°C)\n'
              'Metrik 2: Kelembapan (%)';
        } else {
          _isDualValue = false;
          _testResultMessage = '✓ Terdeteksi: Sensor Single Value\n'
              'Widget akan menampilkan 1 gauge + chart';
        }
      } else {
        // Test BLE/Classic BT
        final characteristic = _characteristicController.text.trim();

        // Classic BT tidak butuh characteristic UUID
        if (mode == ConnectionMode.ble && characteristic.isEmpty) {
          throw Exception('Characteristic tidak boleh kosong');
        }

        // Probe payload asli dari device (bukan hardcode)
        final payload = mode == ConnectionMode.classicBT
            ? await _probeClassicBTPayload(connectionProvider)
            : await _probeBLEPayload(connectionProvider, characteristic);

        debugPrint('[WidgetConfigScreen] Probe result: $payload');
        if (payload != null) {
          debugPrint('[WidgetConfigScreen] Keys found: ${payload.keys.toList()}');
        }

        if (payload != null && DataProvider.isDualPayload(payload)) {
          _isDualValue = true;
          final idKeys = payload.containsKey('suhu') && payload.containsKey('kelembapan');
          _detectedMetric1 = idKeys ? 'suhu' : 'temperature';
          _detectedMetric2 = idKeys ? 'kelembapan' : 'humidity';
          _testResultMessage = '✓ Terdeteksi: Sensor Dual Value\n'
              'Metrik 1: Suhu (°C)\n'
              'Metrik 2: Kelembapan (%)';
        } else {
          _isDualValue = false;
          _testResultMessage = mode == ConnectionMode.classicBT
              ? '✓ Koneksi Classic Bluetooth OK\nSensor Single Value'
              : '✓ Koneksi Bluetooth LE OK\nSensor Single Value';
        }
      }
    } catch (e) {
      _isDualValue = null;
      _testResultMessage = '[X] Test gagal: ${e.toString()}';
    } finally {
      if (mounted) {
        setState(() {
          _isTesting = false;
        });
      }
    }
  }

  Future<void> _saveWidget() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Prevent double-tap - set flag synchronously first
    if (_isSaving) return;
    _isSaving = true;

    setState(() {}); // Trigger UI update

    try {
      final connectionProvider = context.read<ConnectionProvider>();
      final widgetProvider = context.read<WidgetProvider>();

      // Use selected mode or fallback to provider mode
      final mode = _selectedMode ?? connectionProvider.mode;

    // Build params
    Map<String, dynamic>? params;
    String? buttonLabel;
    Map<String, dynamic>? customPayload;

    if (_selectedType == WidgetType.button) {
      params = {
        'onCommand': _onCommandController.text.trim(),
        'offCommand': _offCommandController.text.trim(),
      };
    } else if (_selectedType == WidgetType.pushbutton) {
      buttonLabel = _buttonLabelController.text.trim();
      final rawPayload = _customPayloadController.text.trim();
      customPayload = rawPayload.isEmpty
          ? null
          : jsonDecode(rawPayload) as Map<String, dynamic>;
      final rawRelease = _releasePayloadController.text.trim();
      if (rawRelease.isNotEmpty) {
        params = {
          'releasePayload': jsonDecode(rawRelease) as Map<String, dynamic>,
        };
      }
    } else if (_selectedType == WidgetType.slider) {
      params = {
        'min': double.parse(_minController.text),
        'max': double.parse(_maxController.text),
      };
    } else if (_selectedType == WidgetType.gauge ||
        _selectedType == WidgetType.chart) {
      params = {};

      // Add unit if provided
      if (_unitController.text.isNotEmpty) {
        params['unit'] = _unitController.text;
      }

      // Add dual value detection result
      if (_isDualValue == null &&
          (mode == ConnectionMode.classicBT || mode == ConnectionMode.ble)) {
        // Belum test - auto-probe payload asli saat save
        final characteristic = _characteristicController.text.trim();
        Map<String, dynamic>? payload;
        try {
          if (mode == ConnectionMode.classicBT) {
            payload = await _probeClassicBTPayload(connectionProvider);
          } else if (characteristic.isNotEmpty) {
            payload = await _probeBLEPayload(connectionProvider, characteristic);
          }
        } catch (e) {
          payload = null;
        }
        if (payload != null && DataProvider.isDualPayload(payload)) {
          _isDualValue = true;
          final idKeys = payload.containsKey('suhu') && payload.containsKey('kelembapan');
          _detectedMetric1 = idKeys ? 'suhu' : 'temperature';
          _detectedMetric2 = idKeys ? 'kelembapan' : 'humidity';
        } else if (payload != null) {
          _isDualValue = false;
        }
      }

      if (_isDualValue == true) {
        params['isDualValue'] = true;
        params['metric1'] = _detectedMetric1 ?? 'value1';
        params['metric2'] = _detectedMetric2 ?? 'value2';
        params['unit1'] = '°C';
        params['unit2'] = '%';
      } else if (_isDualValue == false) {
        params['isDualValue'] = false;
      }
    }

    // Parse pin number
    int? pinNumber;
    if (_pinController.text.trim().isNotEmpty) {
      pinNumber = int.tryParse(_pinController.text.trim());
    }

    // Build config
    final config = WidgetConfig(
      id:
          widget.editConfig?.id ??
          '${DateTime.now().millisecondsSinceEpoch}_${_nameController.text.trim().hashCode}',
      name: _nameController.text.trim(),
      type: _selectedType,
      mode: mode,
      httpEndpoint: mode == ConnectionMode.wifi
          ? _endpointController.text.trim()
          : null,
      httpMethod: mode == ConnectionMode.wifi
          ? _httpMethod
          : null,
      bleCharacteristic: (mode == ConnectionMode.ble || mode == ConnectionMode.classicBT)
          ? (_selectedCharacteristic ?? _characteristicController.text.trim())
          : null,
      pinNumber: pinNumber,
      buttonLabel: buttonLabel,
      customPayload: customPayload,
      params: params,
    );

    // Validate
    final error = widgetProvider.validateWidget(config);
    if (error != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error, style: AppTypography.bodyLarge),
          backgroundColor: AppColors.accentRed,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    // Save
    try {
      if (widget.editConfig == null) {
        await widgetProvider.addWidget(config);
      } else {
        await widgetProvider.updateWidget(config);
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to save widget: $e',
              style: AppTypography.bodyLarge,
            ),
            backgroundColor: AppColors.accentRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
}

/// Animated type card with scale press feedback
class _AnimatedTypeCard extends StatefulWidget {
  final WidgetType type;
  final IconData icon;
  final String label;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _AnimatedTypeCard({
    required this.type,
    required this.icon,
    required this.label,
    this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_AnimatedTypeCard> createState() => _AnimatedTypeCardState();
}

class _AnimatedTypeCardState extends State<_AnimatedTypeCard> {
  bool _isPressed = false;

  void _handleTap() async {
    setState(() => _isPressed = true);
    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) {
      setState(() => _isPressed = false);
      widget.onTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.9 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeInOut,
        child: Container(
          width: 100,
          decoration: BoxDecoration(
            color: widget.isSelected ? AppColors.primaryPurple : AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.isSelected ? Colors.transparent : AppColors.borderWhite,
              width: 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                widget.icon,
                size: 32,
                color: widget.isSelected
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
              const SizedBox(height: 8),
              Text(
                widget.label,
                style: AppTypography.bodySmall.copyWith(
                  color: widget.isSelected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontWeight: widget.isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  widget.subtitle!,
                  style: AppTypography.caption.copyWith(
                    color: widget.isSelected
                        ? AppColors.textPrimary.withValues(alpha: 0.7)
                        : AppColors.textTertiary,
                    fontSize: 9,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
