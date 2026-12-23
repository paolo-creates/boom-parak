import 'dart:convert';

import '../core/constants.dart';
import '../data/database.dart';

enum PrinterMode { bluetooth, usb }

enum PrinterProfile { escPos, tspl, cpcl }

enum PaperWidth { mm58, mm80 }

extension PaperWidthInfo on PaperWidth {
  int get columns => this == PaperWidth.mm58 ? 32 : 48;
  String get label =>
      this == PaperWidth.mm58 ? '58 mm / 32 chars' : '80 mm / 48 chars';
}

class PrinterDevice {
  final String id;
  final String name;
  final bool paired;
  final bool permission;
  final int? vid;
  final int? pid;
  const PrinterDevice(this.id, this.name,
      {this.paired = false, this.permission = false, this.vid, this.pid});

  factory PrinterDevice.fromMap(Map m) =>
      PrinterDevice(m['id'] as String, m['name'] as String? ?? 'Unknown device',
          paired: m['paired'] == true,
          permission: m['permission'] == true,
          vid: m['vid'] as int?,
          pid: m['pid'] as int?);
  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'paired': paired,
        'permission': permission,
        'vid': vid,
        'pid': pid,
      };
}

class PrinterSettings {
  final PrinterMode mode;
  final PrinterDevice? bluetooth;
  final PrinterDevice? usb;
  final PaperWidth paper;
  final PrinterProfile profile;
  final bool autoReconnect, autoPrint, autoCut;
  final bool openDrawerOnCash;
  final int drawerPin;
  final String storeName, header, footer;
  final int feedLines, baud;
  const PrinterSettings({
    this.mode = PrinterMode.bluetooth,
    this.bluetooth,
    this.usb,
    this.paper = PaperWidth.mm58,
    this.profile = PrinterProfile.escPos,
    this.autoReconnect = true,
    this.autoPrint = true,
    this.autoCut = false,
    this.openDrawerOnCash = true,
    this.drawerPin = 0,
    this.storeName = kShopName,
    this.header = kShopLine2,
    this.footer = kReceiptFooter,
    this.feedLines = 3,
    this.baud = 9600,
  });
  PrinterDevice? get defaultDevice =>
      mode == PrinterMode.bluetooth ? bluetooth : usb;

  PrinterSettings copyWith(
          {PrinterMode? mode,
          PrinterDevice? bluetooth,
          PrinterDevice? usb,
          bool clearBluetooth = false,
          bool clearUsb = false,
          PaperWidth? paper,
          PrinterProfile? profile,
          bool? autoReconnect,
          bool? autoPrint,
          bool? autoCut,
          bool? openDrawerOnCash,
          int? drawerPin,
          String? storeName,
          String? header,
          String? footer,
          int? feedLines,
          int? baud}) =>
      PrinterSettings(
          mode: mode ?? this.mode,
          bluetooth: clearBluetooth ? null : bluetooth ?? this.bluetooth,
          usb: clearUsb ? null : usb ?? this.usb,
          paper: paper ?? this.paper,
          profile: profile ?? this.profile,
          autoReconnect: autoReconnect ?? this.autoReconnect,
          autoPrint: autoPrint ?? this.autoPrint,
          autoCut: autoCut ?? this.autoCut,
          openDrawerOnCash: openDrawerOnCash ?? this.openDrawerOnCash,
          drawerPin: drawerPin ?? this.drawerPin,
          storeName: storeName ?? this.storeName,
          header: header ?? this.header,
          footer: footer ?? this.footer,
          feedLines: feedLines ?? this.feedLines,
          baud: baud ?? this.baud);

  Map<String, Object?> toMap() => {
        'mode': mode.name,
        'bluetooth': bluetooth?.toMap(),
        'usb': usb?.toMap(),
        'paper': paper.name,
        'profile': profile.name,
        'autoReconnect': autoReconnect,
        'autoPrint': autoPrint,
        'autoCut': autoCut,
        'openDrawerOnCash': openDrawerOnCash,
        'drawerAutoDefaultVersion': 1,
        'drawerPin': drawerPin,
        'storeName': storeName,
        'header': header,
        'footer': footer,
        'feedLines': feedLines,
        'baud': baud,
      };
  factory PrinterSettings.fromMap(Map m) => PrinterSettings(
        mode:
            PrinterMode.values.where((v) => v.name == m['mode']).firstOrNull ??
                PrinterMode.bluetooth,
        bluetooth: m['bluetooth'] is Map
            ? PrinterDevice.fromMap(m['bluetooth'] as Map)
            : null,
        usb: m['usb'] is Map ? PrinterDevice.fromMap(m['usb'] as Map) : null,
        paper:
            PaperWidth.values.where((v) => v.name == m['paper']).firstOrNull ??
                PaperWidth.mm58,
        profile: PrinterProfile.values
                .where((v) => v.name == m['profile'])
                .firstOrNull ??
            PrinterProfile.escPos,
        autoReconnect: m['autoReconnect'] as bool? ?? true,
        autoPrint: m['autoPrint'] as bool? ?? true,
        autoCut: m['autoCut'] as bool? ?? false,
        openDrawerOnCash: m['openDrawerOnCash'] as bool? ?? true,
        drawerPin: m['drawerPin'] == 1 ? 1 : 0,
        storeName: m['storeName'] as String? ?? kShopName,
        header: m['header'] as String? ?? kShopLine2,
        footer: m['footer'] as String? ?? kReceiptFooter,
        feedLines: (m['feedLines'] as int? ?? 3).clamp(0, 10),
        baud: m['baud'] as int? ?? 9600,
      );
}

class PrinterSettingsRepository {
  const PrinterSettingsRepository();
  Future<PrinterSettings> load() async {
    final raw = await DatabaseHelper.instance.getSetting('printer_settings_v1');
    if (raw == null) return const PrinterSettings();
    try {
      final values = jsonDecode(raw) as Map;
      if (values['drawerAutoDefaultVersion'] == null) {
        // Enable automatic cash drawer opening once for existing installs.
        values['openDrawerOnCash'] = true;
        final settings = PrinterSettings.fromMap(values);
        try {
          await save(settings);
        } catch (_) {
          // Keep the drawer enabled for this session if persistence fails.
        }
        return settings;
      }
      return PrinterSettings.fromMap(values);
    } on FormatException {
      return const PrinterSettings();
    } on TypeError {
      return const PrinterSettings();
    }
  }

  Future<void> save(PrinterSettings settings) => DatabaseHelper.instance
      .setSetting('printer_settings_v1', jsonEncode(settings.toMap()));
}
