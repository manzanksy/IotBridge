import 'package:material_ui/material_ui.dart';

/// Wrapper that adds scale animation to any button widget
class AnimatedButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;

  const AnimatedButton({
    super.key,
    required this.child,
    required this.onPressed,
  });

  @override
  State<AnimatedButton> createState() => _AnimatedButtonState();
}

class _AnimatedButtonState extends State<AnimatedButton> {
  bool _isPressed = false;

  void _handleTap() async {
    debugPrint('[AnimatedButton] Tap detected, onPressed: ${widget.onPressed != null ? "SET" : "NULL"}');
    if (widget.onPressed == null) {
      debugPrint('[AnimatedButton] onPressed is null, ignoring tap');
      return;
    }

    setState(() => _isPressed = true);
    await Future.delayed(const Duration(milliseconds: 100));
    if (mounted) {
      setState(() => _isPressed = false);
      widget.onPressed!();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeInOut,
        child: IgnorePointer(
          ignoring: true, // Always ignore child gestures, parent GestureDetector handles tap
          child: widget.child,
        ),
      ),
    );
  }
}
