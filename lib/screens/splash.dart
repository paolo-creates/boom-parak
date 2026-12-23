import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/app_logo.dart';

/// Launch screen. The logo sits exactly where the native launch screen draws
/// it, so there is no jump; a progress bar then fades in underneath.
/// The bar fills over about 1.6 seconds and waits at 92% until data is ready.
class SplashLayer extends StatefulWidget {
  final bool loaded;
  const SplashLayer({super.key, required this.loaded});

  @override
  State<SplashLayer> createState() => _SplashLayerState();
}

class _SplashLayerState extends State<SplashLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _status(double p) {
    if (p < .3) return 'Starting up';
    if (p < .65) return 'Opening your database';
    if (p < 1) return 'Loading your products';
    return 'Ready';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final logo = 190.0;
    return ColoredBox(
      color: c.bg,
      child: LayoutBuilder(builder: (context, box) {
        return Stack(children: [
          Center(child: LogoTile(size: logo)),
          Positioned(
            left: 0,
            right: 0,
            top: box.maxHeight / 2 + logo / 2 + 32,
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) {
                    final t = Curves.easeInOut.transform(_c.value);
                    final p = widget.loaded ? t : (t > .92 ? .92 : t);
                    return SizedBox(
                      width: context.u(320),
                      child: Column(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Stack(children: [
                            Container(height: 8, color: c.border),
                            FractionallySizedBox(
                              widthFactor: p,
                              child: Container(height: 8, color: c.accent),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 10),
                        Row(children: [
                          Text(_status(p),
                              style: sans(13,
                                  w: FontWeight.w600, color: c.muted)),
                          const Spacer(),
                          Text('${(p * 100).round()}%',
                              style: mono(13, w: FontWeight.w700)),
                        ]),
                      ]),
                    );
                  },
                ),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}
