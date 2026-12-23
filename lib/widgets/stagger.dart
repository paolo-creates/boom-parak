import 'package:flutter/material.dart';

/// One-shot staggered entrance, driven by a single controller per screen.
class Stagger extends StatelessWidget {
  final Animation<double> anim;
  final double start;
  final Widget child;
  final Offset slide;
  const Stagger({
    super.key,
    required this.anim,
    required this.start,
    required this.child,
    this.slide = const Offset(0, .08),
  });

  @override
  Widget build(BuildContext context) {
    final s = start.clamp(0.0, .7).toDouble();
    final a = anim.drive(
        CurveTween(curve: Interval(s, s + .3, curve: Curves.easeOutCubic)));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: a.drive(Tween(begin: slide, end: Offset.zero)),
        child: child,
      ),
    );
  }
}
