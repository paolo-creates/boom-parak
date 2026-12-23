import 'dart:async';

import 'package:flutter/material.dart';

import '../../printing/printer_service.dart';
import '../../printing/printer_settings.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});
  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen>
    with WidgetsBindingObserver {
  final printer = PrinterService.instance;
  final devices = <String, PrinterDevice>{};
  late final TextEditingController name =
      TextEditingController(text: printer.settings.storeName);
  late final TextEditingController header =
      TextEditingController(text: printer.settings.header);
  late final TextEditingController footer =
      TextEditingController(text: printer.settings.footer);
  late final TextEditingController baud =
      TextEditingController(text: '${printer.settings.baud}');
  StreamSubscription<void>? changes;
  bool working = false;
  PrinterSettings get s => printer.settings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    changes = printer.devicesChanged.listen((_) {
      if (!working) _run(_refresh);
    });
    if (printer.supported && s.mode == PrinterMode.usb) _run(_refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !working && printer.supported) {
      _run(_refresh);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    changes?.cancel();
    name.dispose();
    header.dispose();
    footer.dispose();
    baud.dispose();
    super.dispose();
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (working) return;
    setState(() => working = true);
    try {
      await action();
    } catch (e) {
      message('${e is StateError ? e.message : e}');
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _refresh() async {
    final list = s.mode == PrinterMode.usb
        ? await printer.usbDevices()
        : await printer.bluetoothPermissions()
            ? await printer.paired()
            : <PrinterDevice>[];
    if (!mounted) return;
    setState(() {
      devices
        ..clear()
        ..addEntries(list.map((d) => MapEntry(d.id, d)));
    });
  }

  Future<void> _scan() async {
    if (!await printer.bluetoothPermissions()) {
      message('Bluetooth permission is required.');
      return;
    }
    final paired = await printer.paired();
    final nearby = await printer.scan();
    if (!mounted) return;
    setState(() {
      devices
        ..clear()
        ..addEntries([...nearby, ...paired].map((d) => MapEntry(d.id, d)));
    });
  }

  Future<void> _select(PrinterDevice d) async {
    if (s.mode == PrinterMode.bluetooth && !d.paired) {
      if (!await printer.pair(d.id)) {
        throw StateError('Could not start pairing.');
      }
      message('Complete pairing on Android, then tap Refresh.');
      return;
    }
    if (s.mode == PrinterMode.usb && !await printer.usbPermission(d.id)) {
      throw StateError('USB permission was denied.');
    }
    await printer.save(s.mode == PrinterMode.bluetooth
        ? s.copyWith(bluetooth: d)
        : s.copyWith(usb: d));
    if (!await printer.connect()) {
      message(printer.error ?? 'Connection failed.');
    }
  }

  Future<void> _saveFields() async {
    final rate = int.tryParse(baud.text);
    if (rate == null || rate < 300 || rate > 921600) {
      message('Enter a valid USB baud rate.');
      return;
    }
    await printer.save(s.copyWith(
        storeName: name.text.trim(),
        header: header.text.trim(),
        footer: footer.text.trim(),
        baud: rate));
    message('Receipt settings saved.');
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: printer,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Printer Settings')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!printer.supported)
                const Text('Direct printing is available on Android.'),
              Text('Connection', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              SegmentedButton<PrinterMode>(
                segments: const [
                  ButtonSegment(
                      value: PrinterMode.bluetooth, label: Text('Bluetooth')),
                  ButtonSegment(
                      value: PrinterMode.usb, label: Text('Wired (USB OTG)')),
                ],
                selected: {s.mode},
                onSelectionChanged: working
                    ? null
                    : (v) => _run(() async {
                          await printer.save(s.copyWith(mode: v.first));
                          if (mounted) setState(devices.clear);
                          if (v.first == PrinterMode.usb && printer.supported) {
                            await _refresh();
                          }
                        }),
              ),
              ListTile(
                leading: Icon(printer.state == PrinterConnectionState.connected
                    ? Icons.check_circle
                    : Icons.print_disabled_outlined),
                title: Text('Status: ${printer.state.name}'),
                subtitle: Text(printer.error ??
                    s.defaultDevice?.name ??
                    'No default printer'),
              ),
              Wrap(spacing: 8, children: [
                OutlinedButton(
                    onPressed: working || printer.busy || !printer.supported
                        ? null
                        : () => _run(_refresh),
                    child: const Text('Refresh devices')),
                if (s.mode == PrinterMode.bluetooth)
                  OutlinedButton(
                      onPressed: working || !printer.supported
                          ? null
                          : () => _run(_scan),
                      child: const Text('Scan nearby')),
                OutlinedButton(
                    onPressed: working || printer.busy || !printer.supported
                        ? null
                        : () => _run(() async {
                              if (printer.state ==
                                  PrinterConnectionState.connected) {
                                await printer.disconnect();
                              } else if (!await printer.connect()) {
                                message(printer.error ?? 'Connection failed.');
                              }
                            }),
                    child: Text(
                        printer.state == PrinterConnectionState.connected
                            ? 'Disconnect'
                            : 'Connect')),
                OutlinedButton(
                    onPressed: working || printer.busy || !printer.supported
                        ? null
                        : () => _run(() async {
                              final ok = await printer.testPrint();
                              message(ok
                                  ? 'Test sent to printer.'
                                  : printer.error ?? 'Test failed.');
                            }),
                    child: const Text('Test Print')),
              ]),
              if (working) const LinearProgressIndicator(),
              for (final d in devices.values)
                ListTile(
                  title: Text(d.name),
                  subtitle: Text(s.mode == PrinterMode.bluetooth
                      ? '${d.id} · ${d.paired ? "Paired" : "Nearby"}${s.defaultDevice?.id == d.id && printer.state == PrinterConnectionState.connected ? " · Connected" : ""}'
                      : 'VID ${d.vid} / PID ${d.pid} · ${d.permission ? "Permitted" : "Permission needed"}${s.defaultDevice?.id == d.id && printer.state == PrinterConnectionState.connected ? " · Connected" : ""}'),
                  trailing: TextButton(
                      onPressed: working ? null : () => _run(() => _select(d)),
                      child: Text(s.defaultDevice?.id == d.id
                          ? 'Default'
                          : s.mode == PrinterMode.bluetooth && !d.paired
                              ? 'Pair'
                              : 'Select')),
                ),
              if (s.defaultDevice != null)
                TextButton(
                    onPressed: working
                        ? null
                        : () => _run(() => printer.save(
                            s.mode == PrinterMode.bluetooth
                                ? s.copyWith(clearBluetooth: true)
                                : s.copyWith(clearUsb: true))),
                    child: const Text('Forget saved printer')),
              const Divider(height: 32),
              Text('Printer profile',
                  style: Theme.of(context).textTheme.titleLarge),
              DropdownButtonFormField<PaperWidth>(
                  initialValue: s.paper,
                  decoration: const InputDecoration(labelText: 'Paper width'),
                  items: [
                    for (final p in PaperWidth.values)
                      DropdownMenuItem(value: p, child: Text(p.label))
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _run(() => printer.save(s.copyWith(paper: v)));
                    }
                  }),
              DropdownButtonFormField<PrinterProfile>(
                  initialValue: s.profile,
                  decoration:
                      const InputDecoration(labelText: 'Command language'),
                  items: const [
                    DropdownMenuItem(
                        value: PrinterProfile.escPos, child: Text('ESC/POS')),
                    DropdownMenuItem(
                        value: PrinterProfile.tspl,
                        child: Text('TSPL (not supported)')),
                    DropdownMenuItem(
                        value: PrinterProfile.cpcl,
                        child: Text('CPCL (not supported)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _run(() => printer.save(s.copyWith(profile: v)));
                    }
                  }),
              const Text(
                  'Use ESC/POS for receipt printing. TSPL and CPCL require a different renderer.'),
              SwitchListTile(
                  title: const Text('Auto reconnect'),
                  value: s.autoReconnect,
                  onChanged: (v) =>
                      _run(() => printer.save(s.copyWith(autoReconnect: v)))),
              SwitchListTile(
                  title: const Text('Auto-print after payment'),
                  value: s.autoPrint,
                  onChanged: (v) =>
                      _run(() => printer.save(s.copyWith(autoPrint: v)))),
              SwitchListTile(
                  title: const Text('Open drawer on cash payment'),
                  value: s.openDrawerOnCash,
                  onChanged: (v) => _run(
                      () => printer.save(s.copyWith(openDrawerOnCash: v)))),
              DropdownButtonFormField<int>(
                  initialValue: s.drawerPin,
                  decoration: const InputDecoration(labelText: 'Drawer pin'),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Pin 0')),
                    DropdownMenuItem(value: 1, child: Text('Pin 1')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      _run(() => printer.save(s.copyWith(drawerPin: v)));
                    }
                  }),
              OutlinedButton.icon(
                  onPressed: working || printer.busy || !printer.supported
                      ? null
                      : () => _run(() async {
                            final ok =
                                await printer.openDrawer(reconnect: true);
                            message(ok
                                ? 'Drawer command sent.'
                                : printer.drawerError ??
                                    'Drawer command failed.');
                          }),
                  icon: const Icon(Icons.point_of_sale),
                  label: const Text('Test Drawer')),
              SwitchListTile(
                  title: const Text('Auto-cut (if supported)'),
                  value: s.autoCut,
                  onChanged: (v) =>
                      _run(() => printer.save(s.copyWith(autoCut: v)))),
              const Text('Feed lines after receipt'),
              Slider(
                  value: s.feedLines.toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  label: '${s.feedLines}',
                  onChanged: (v) {
                    if (!working) {
                      _run(
                          () => printer.save(s.copyWith(feedLines: v.round())));
                    }
                  }),
              const Divider(height: 32),
              Text('Receipt text',
                  style: Theme.of(context).textTheme.titleLarge),
              TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Store name')),
              TextField(
                  controller: header,
                  decoration: const InputDecoration(labelText: 'Header')),
              TextField(
                  controller: footer,
                  decoration: const InputDecoration(labelText: 'Footer')),
              TextField(
                  controller: baud,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'USB serial baud rate')),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: working ? null : () => _run(_saveFields),
                  child: const Text('Save receipt text')),
            ],
          ),
        ),
      );
}
