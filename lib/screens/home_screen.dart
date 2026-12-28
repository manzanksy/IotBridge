import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/connection_provider.dart' as cp;
import '../providers/widget_provider.dart';
import '../models/widget_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/connection_badge.dart';
import '../widgets/control_widgets/button_widget.dart';
import '../widgets/control_widgets/pushbutton_widget.dart';
import '../widgets/control_widgets/slider_widget.dart';
import '../widgets/monitor_widgets/combined_monitor_widget.dart';
import '../widgets/monitor_widgets/dual_monitor_widget.dart';
import 'connection_screen.dart';
import 'widget_config_screen.dart';

/// Home screen with widget dashboard
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final ValueNotifier<bool> _fabMenuOpen = ValueNotifier(false);
  late AnimationController _fabAnimationController;
  String? _activeMode; // 'edit' atau 'delete'
  bool _showMenuItems = true; // Control visibility menu items

  @override
  void initState() {
    super.initState();
    _fabAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _fabMenuOpen.dispose();
    _fabAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Safeguard for web resize edge case
            if (constraints.maxHeight < 100 || constraints.maxWidth < 100) {
              return const SizedBox.shrink();
            }

            return Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildWidgetGrid()),
              ],
            );
          },
        ),
      ),
      floatingActionButton: _buildFAB(),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // App title
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('IoTBridge', style: AppTypography.headingLarge),
              const SizedBox(height: 4),
              Text(
                'IoT Controller',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          // Right side: connection badge
          Row(
            children: [
              Consumer<cp.ConnectionProvider>(
                builder: (context, provider, child) {
                  // Show reconnecting indicator
                  if (provider.state == cp.ConnectionState.reconnecting) {
                    return _buildReconnectingBadge();
                  }

                  return ConnectionBadge(
                    isConnected: provider.isConnected,
                    connectionMode: provider.mode,
                    deviceName: provider.connectedDeviceName,
                    onTap: () => _navigateToConnection(),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWidgetGrid() {
    return Consumer<WidgetProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return _buildLoadingState();
        }

        if (provider.isEmpty) {
          return _buildEmptyState();
        }

        final widgets = provider.orderedWidgets;
        final Set<String> renderedIds = {}; // Track yang sudah dirender
        final List<Widget> renderedWidgets = [];

        for (int i = 0; i < widgets.length; i++) {
          final config = widgets[i];

          // Skip kalau sudah dirender sebagai pair
          if (renderedIds.contains(config.id)) continue;

          final isMonitor = config.type == WidgetType.gauge ||
                           config.type == WidgetType.chart;

          if (isMonitor) {
            // Monitor: full width
            renderedWidgets.add(
              Padding(
                key: ValueKey(config.id),
                padding: const EdgeInsets.only(bottom: 16),
                child: Material(
                  color: Colors.transparent,
                  child: _withEditDeleteButtons(
                    config,
                    _buildWidgetByType(config),
                  ),
                ),
              ),
            );
            renderedIds.add(config.id);
          } else {
            // Control widget: scan ke depan cari control lain yang belum dipair
            WidgetConfig? pairConfig;

            for (int j = i + 1; j < widgets.length; j++) {
              final candidate = widgets[j];
              if (renderedIds.contains(candidate.id)) continue;

              final isControl = candidate.type == WidgetType.button ||
                               candidate.type == WidgetType.pushbutton ||
                               candidate.type == WidgetType.slider;

              if (isControl) {
                pairConfig = candidate;
                break;
              }
            }

            if (pairConfig != null) {
              // Pair dengan control widget yang ditemukan
              renderedWidgets.add(
                Padding(
                  key: ValueKey('pair_${config.id}_${pairConfig.id}'),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: _withEditDeleteButtons(
                            config,
                            _buildWidgetByType(config),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: _withEditDeleteButtons(
                            pairConfig,
                            _buildWidgetByType(pairConfig),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
              renderedIds.add(config.id);
              renderedIds.add(pairConfig.id);
            } else {
              // Single control (tidak ada pasangan)
              renderedWidgets.add(
                Padding(
                  key: ValueKey(config.id),
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: _withEditDeleteButtons(
                            config,
                            _buildWidgetByType(config),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(child: SizedBox()),
                    ],
                  ),
                ),
              );
              renderedIds.add(config.id);
            }
          }
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ListView(
            children: renderedWidgets,
          ),
        );
      },
    );
  }

  /// Wraps widget dengan tombol edit/delete di kanan atas sesuai mode aktif
  Widget _withEditDeleteButtons(WidgetConfig config, Widget child) {
    return Stack(
      children: [
        child,
        // Edit button - muncul saat mode edit aktif
        if (_activeMode == 'edit')
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  _editWidget(config);
                },
                customBorder: const CircleBorder(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPurple.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.edit,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        // Delete button - muncul saat mode delete aktif
        if (_activeMode == 'delete')
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  _deleteWidget(config);
                },
                customBorder: const CircleBorder(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentRed.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.delete,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWidgetByType(WidgetConfig config) {
    switch (config.type) {
      case WidgetType.button:
        return ButtonWidget(config: config);
      case WidgetType.pushbutton:
        return PushbuttonWidget(config: config);
      case WidgetType.slider:
        return SliderWidget(config: config);
      case WidgetType.gauge:
      case WidgetType.chart:
        // Check if dual value sensor
        final isDualValue = config.params?['isDualValue'] == true;
        if (isDualValue) {
          return DualMonitorWidget(config: config);
        } else {
          return CombinedMonitorWidget(config: config);
        }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.widgets_outlined, size: 80, color: AppColors.textTertiary),
          const SizedBox(height: 24),
          Text(
            'Belum ada widget',
            style: AppTypography.headingMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + untuk menambah widget pertama',
            style: AppTypography.bodyLarge.copyWith(
              color: AppColors.textTertiary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryPurple),
      ),
    );
  }

  Widget _buildFAB() {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomRight,
      children: [
        // Menu items yang muncul di atas FAB
        Consumer<WidgetProvider>(
          builder: (context, provider, child) {
            return ValueListenableBuilder<bool>(
              valueListenable: _fabMenuOpen,
              builder: (context, isOpen, child) {
                final hasWidgets = !provider.isEmpty;

                return Positioned(
                  bottom: 0,
                  right: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Delete Widget - muncul paling akhir, hide saat mode aktif
                      Visibility(
                        visible: _showMenuItems,
                        maintainSize: false,
                        maintainAnimation: true,
                        maintainState: true,
                        child: AnimatedSlide(
                          offset: (isOpen && _showMenuItems) ? Offset.zero : const Offset(0, 2),
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: (isOpen && _showMenuItems) ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOut,
                            child: _buildFABMenuItem(
                              icon: Icons.delete,
                              label: 'Hapus Widget',
                              color: hasWidgets ? AppColors.accentRed : AppColors.textTertiary,
                              enabled: hasWidgets,
                              onTap: hasWidgets ? _activateDeleteMode : null,
                            ),
                          ),
                        ),
                      ),
                      if (_showMenuItems) const SizedBox(height: 10),
                      // Edit Widget - muncul kedua, hide saat mode aktif
                      Visibility(
                        visible: _showMenuItems,
                        maintainSize: false,
                        maintainAnimation: true,
                        maintainState: true,
                        child: AnimatedSlide(
                          offset: (isOpen && _showMenuItems) ? Offset.zero : const Offset(0, 2),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: (isOpen && _showMenuItems) ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 350),
                            curve: Curves.easeOut,
                            child: _buildFABMenuItem(
                              icon: Icons.edit,
                              label: 'Edit Widget',
                              color: hasWidgets ? AppColors.primaryPurple : AppColors.textTertiary,
                              enabled: hasWidgets,
                              onTap: hasWidgets ? _activateEditMode : null,
                            ),
                          ),
                        ),
                      ),
                      if (_showMenuItems) const SizedBox(height: 10),
                      // Add Widget - muncul pertama, hide saat mode aktif
                      Visibility(
                        visible: _showMenuItems,
                        maintainSize: false,
                        maintainAnimation: true,
                        maintainState: true,
                        child: AnimatedSlide(
                          offset: (isOpen && _showMenuItems) ? Offset.zero : const Offset(0, 2),
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: (isOpen && _showMenuItems) ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                            child: _buildFABMenuItem(
                              icon: Icons.add_circle_outline,
                              label: 'Tambah Widget',
                              color: AppColors.primaryPurple,
                              enabled: true,
                              onTap: _addWidget,
                            ),
                          ),
                        ),
                      ),
                      if (_showMenuItems) const SizedBox(height: 10),
                      // FAB Button - tetap di bawah
                      ValueListenableBuilder<bool>(
                        valueListenable: _fabMenuOpen,
                        builder: (context, isOpen, child) {
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                if (_fabMenuOpen.value) {
                                  _fabAnimationController.reverse();
                                  // Tutup mode edit/delete dan restore menu items
                                  setState(() {
                                    _activeMode = null;
                                    _showMenuItems = true;
                                  });
                                } else {
                                  _fabAnimationController.forward();
                                  // Reset menu items visibility saat buka
                                  setState(() {
                                    _showMenuItems = true;
                                  });
                                }
                                _fabMenuOpen.value = !_fabMenuOpen.value;
                              },
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryPurple,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    transitionBuilder: (child, animation) {
                                      final rotate = Tween<double>(
                                        begin: 0.25, // 90 derajat
                                        end: 0.0,
                                      ).animate(
                                        CurvedAnimation(
                                          parent: animation,
                                          curve: Curves.easeOutCubic,
                                        ),
                                      );
                                      return RotationTransition(
                                        turns: rotate,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Icon(
                                      isOpen ? Icons.clear : Icons.apps,
                                      key: ValueKey(isOpen),
                                      size: 24,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildFABMenuItem({
    required IconData icon,
    required String label,
    required Color color,
    required bool enabled,
    VoidCallback? onTap,
  }) {
    return _AnimatedFABMenuItem(
      icon: icon,
      color: color,
      enabled: enabled,
      onTap: enabled ? onTap : null,
    );
  }

  void _activateEditMode() {
    setState(() {
      _activeMode = 'edit';
      _showMenuItems = false; // Hide menu items dengan animasi turun
    });
  }

  void _activateDeleteMode() {
    setState(() {
      _activeMode = 'delete';
      _showMenuItems = false; // Hide menu items dengan animasi turun
    });
  }

  void _addWidget() {
    // Tutup menu saat tambah widget
    _fabMenuOpen.value = false;
    _fabAnimationController.reverse();

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const WidgetConfigScreen()),
    );
  }

  void _editWidget(WidgetConfig config) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WidgetConfigScreen(editConfig: config),
      ),
    );
  }

  void _deleteWidget(WidgetConfig config) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Hapus Widget', style: AppTypography.headingMedium),
        content: Text(
          'Yakin ingin menghapus "${config.name}"?',
          style: AppTypography.bodyLarge,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Batal',
              style: AppTypography.bodyLarge.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              context.read<WidgetProvider>().deleteWidget(config.id);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Widget dihapus',
                    style: AppTypography.bodyLarge,
                  ),
                  backgroundColor: AppColors.accentGreen,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            },
            child: Text(
              'Hapus',
              style: AppTypography.bodyLarge.copyWith(
                color: AppColors.accentRed,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToConnection() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ConnectionScreen()),
    );
  }

  Widget _buildReconnectingBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.accentGold),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Reconnecting...',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.accentGold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedFABMenuItem extends StatefulWidget {
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback? onTap;

  const _AnimatedFABMenuItem({
    required this.icon,
    required this.color,
    required this.enabled,
    this.onTap,
  });

  @override
  State<_AnimatedFABMenuItem> createState() => _AnimatedFABMenuItemState();
}

class _AnimatedFABMenuItemState extends State<_AnimatedFABMenuItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: widget.enabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: widget.enabled ? () => setState(() => _isPressed = false) : null,
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: _isPressed
              ? widget.color.withValues(alpha: 0.2)
              : AppColors.cardBackground,
          shape: BoxShape.circle,
          border: Border.all(
            color: _isPressed ? widget.color : AppColors.borderWhite,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          widget.icon,
          color: widget.color,
          size: 22,
        ),
      ),
    );
  }
}
