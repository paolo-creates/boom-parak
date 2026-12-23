import 'package:flutter/material.dart';

import '../core/theme.dart';

class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * .12),
        child: Image.asset('assets/images/logo.png',
            width: size, height: size, fit: BoxFit.contain),
      );
}

/// The logo in a rounded bordered tile, as at the top of the side rail.
class LogoTile extends StatelessWidget {
  final double size;
  const LogoTile({super.key, this.size = 60});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * .05),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * .28),
          border: Border.all(color: context.c.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * .22),
          child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
        ),
      );
}
