import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'screens/auth_screen.dart';
import 'state/app_state.dart';

class PosApp extends StatelessWidget {
  const PosApp({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.select<AppState, bool>((s) => s.dark);
    return MaterialApp(
      title: kShopName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(dark: false),
      darkTheme: buildTheme(dark: true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      // Text grows and shrinks with the tablet's screen width so it stays
      // readable without crowding: 1.0 at 1280dp wide, 0.85 to 1.4 around it.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final k = (mq.size.width / 1280).clamp(.85, 1.4).toDouble();
        return MediaQuery(
          data: mq.copyWith(
              textScaler: TextScaler.linear(k * mq.textScaler.scale(1.0))),
          child: child!,
        );
      },
      home: const AuthGate(),
    );
  }
}
