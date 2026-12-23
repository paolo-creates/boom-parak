import 'package:flutter/material.dart';

import 'printer_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(children: [
          ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Printer Settings'),
              subtitle: const Text('Devices, receipt layout and printing'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const PrinterSettingsScreen()))),
        ]),
      );
}
