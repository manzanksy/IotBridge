import 'package:material_ui/material_ui.dart';

/// Simple animated container that scales on press
class PressableCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const PressableCard({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  State<PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<PressableCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) {
        debugPrint('[PressableCard] onTapDown');
        setState(() => _isPressed = true);
      },
      onTapUp: widget.onTap == null ? null : (_) {
        debugPrint('[PressableCard] onTapUp - calling callback');
        setState(() => _isPressed = false);
        widget.onTap!();
      },
      onTapCancel: () {
        debugPrint('[PressableCard] onTapCancel');
        setState(() => _isPressed = false);
      },
      behavior: HitTestBehavior.translucent,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
