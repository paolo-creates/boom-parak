import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/supabase_config.dart';
import 'data/database.dart';
import 'state/app_state.dart';
import 'printing/printer_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Read the saved theme before the first frame so the loading screen already
  // uses it. With nothing saved yet, follow the device's own light/dark setting.
  final stored = await DatabaseHelper.instance.getSetting('dark');
  final dark = stored == null
      ? WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark
      : stored == '1';
  await PrinterService.instance.init();

  runApp(ChangeNotifierProvider(
    create: (_) => AppState(dark: dark),
    child: const PosApp(),
  ));
}
