import 'package:flutter/animation.dart';

/// App animation constants and curves
class AppAnimations {
  AppAnimations._(); // Private constructor

  // Durations (in milliseconds)
  static const Duration pageTransition = Duration(milliseconds: 300);
  static const Duration cardTap = Duration(milliseconds: 100);
  static const Duration toggleSwitch = Duration(milliseconds: 200);
  static const Duration fabTap = Duration(milliseconds: 150);
  static const Duration shimmerLoading = Duration(milliseconds: 1500);
  static const Duration slideIn = Duration(milliseconds: 250);
  static const Duration widgetTypeTap = Duration(milliseconds: 100);
  static const Duration widgetTypeSwitch = Duration(milliseconds: 200);
  static const Duration formFieldTransition = Duration(milliseconds: 200);

  // Curves
  static const Curve easeOut = Curves.easeOut;
  static const Curve easeInOut = Curves.easeInOut;
  static const Curve spring = Curves.elasticOut;
  static const Curve smooth = Curves.easeInOutCubic;
}
