import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import 'esc_pos_receipt_builder.dart';
import 'printer_settings.dart';

enum PrinterConnectionState { disconnected, connecting, connected, error }

abstract class PrinterTransport {
  Future<void> connect(PrinterDevice device, PrinterSettings settings);
  Future<void> disconnect();
  Future<void> write(Uint8List bytes);

  Future<void> kickDrawer({int pin = 0, int t1 = 25, int t2 = 250}) {
    if ((pin != 0 && pin != 1) || t1 < 0 || t1 > 255 || t2 < 0 || t2 > 255) {
      throw ArgumentError('Invalid drawer pin or pulse timing.');
    }
    final bytes = Uint8List.fromList([0x1B, 0x70, pin, t1, t2]);
    if (kDebugMode) {
      debugPrint(
          'Drawer command ${bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ')}');
    }
    return write(bytes);
  }
}

const _channel = MethodChannel('boom_parak/printer');

class BluetoothPrinterTransport extends PrinterTransport {
  @override
  Future<void> connect(PrinterDevice device, PrinterSettings settings) async {
    await _channel
        .invokeMethod('connect', {'mode': 'bluetooth', 'id': device.id});
  }

  @override
  Future<void> disconnect() async {
    await _channel.invokeMethod('disconnect');
  }

  @override
  Future<void> write(Uint8List bytes) async {
    await _channel.invokeMethod('write', bytes);
  }
}

class UsbPrinterTransport extends PrinterTransport {
  @override
  Future<void> connect(PrinterDevice device, PrinterSettings settings) async {
    await _channel.invokeMethod('connect', {
      'mode': 'usb',
      'id': device.id,
      'vid': device.vid,
      'pid': device.pid,
      'baud': settings.baud
    });
  }

  @override
  Future<void> disconnect() async {
    await _channel.invokeMethod('disconnect');
  }

  @override
  Future<void> write(Uint8List bytes) async {
    await _channel.invokeMethod('write', bytes);
  }
}

class PrinterService extends ChangeNotifier {
  static final instance = PrinterService();
  final _states = StreamController<PrinterConnectionState>.broadcast();
  final _devices = StreamController<void>.broadcast();
  Stream<PrinterConnectionState> get connectionStateStream => _states.stream;
  Stream<void> get devicesChanged => _devices.stream;
  final _repository = const PrinterSettingsRepository();
  final _bluetooth = BluetoothPrinterTransport();
  final _usb = UsbPrinterTransport();
  PrinterSettings settings = const PrinterSettings();
  PrinterConnectionState state = PrinterConnectionState.disconnected;
  String? error;
  int? failedSaleId;
  int? failedDrawerSaleId;
  String? drawerError;
  bool busy = false;
  bool _initialized = false;
  String? _connectedKey;
  Timer? _reconnectTimer;
  Future<void> _tail = Future<void>.value();
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  PrinterTransport get _transport =>
      settings.mode == PrinterMode.bluetooth ? _bluetooth : _usb;
  String? get _key => settings.defaultDevice == null
      ? null
      : '${settings.mode.name}:${settings.defaultDevice!.id}';

  void _state(PrinterConnectionState value, [String? message]) {
    state = value;
    error = message;
    _states.add(value);
    notifyListeners();
  }

  Future<T> _queue<T>(Future<T> Function() action) {
    final result = _tail.then((_) async {
      busy = true;
      notifyListeners();
      try {
        return await action();
      } finally {
        busy = false;
        notifyListeners();
      }
    });
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    settings = await _repository.load();
    notifyListeners();
    if (!supported) return;
    const EventChannel('boom_parak/printer_events')
        .receiveBroadcastStream()
        .listen((event) {
      if (event is! Map) return;
      if (event['state'] == 'devicesChanged') {
        _devices.add(null);
        if (settings.autoReconnect &&
            settings.mode == PrinterMode.usb &&
            state != PrinterConnectionState.connected &&
            _key != null) {
          unawaited(connect());
        }
      } else if (event['state'] == 'disconnected' && event['message'] != null) {
        _connectedKey = null;
        _state(PrinterConnectionState.disconnected, event['message'] as String);
        if (settings.mode == PrinterMode.bluetooth) _scheduleReconnect();
      }
    }, onError: (Object e) {
      _state(PrinterConnectionState.error, '$e');
    });
    if (settings.autoReconnect && _key != null) unawaited(connect());
  }

  Future<void> save(PrinterSettings next) => _queue(() async {
        final previous = _key;
        final previousBaud = settings.baud;
        await _repository.save(next);
        settings = next;
        if (previous != _key || previousBaud != next.baud) {
          _reconnectTimer?.cancel();
          if (supported) {
            try {
              await _transport.disconnect();
            } catch (_) {}
          }
          _connectedKey = null;
          _state(PrinterConnectionState.disconnected);
        }
        notifyListeners();
      });

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    if (!settings.autoReconnect || _key == null) return;
    _reconnectTimer = Timer(const Duration(seconds: 15), () async {
      if (!settings.autoReconnect ||
          _key == null ||
          state == PrinterConnectionState.connected) {
        return;
      }
      if (!await connect()) _scheduleReconnect();
    });
  }

  Future<bool> bluetoothPermissions() async =>
      await _channel.invokeMethod<bool>('permissions') ?? false;
  Future<List<PrinterDevice>> _list(String method) async {
    final list = await _channel.invokeListMethod<dynamic>(method) ?? [];
    return list.map((e) => PrinterDevice.fromMap(e as Map)).toList();
  }

  Future<List<PrinterDevice>> paired() => _list('paired');
  Future<List<PrinterDevice>> scan() => _list('scan');
  Future<List<PrinterDevice>> usbDevices() => _list('usbDevices');
  Future<bool> pair(String id) async =>
      await _channel.invokeMethod<bool>('pair', {'id': id}) ?? false;
  Future<bool> usbPermission(String id) async =>
      await _channel.invokeMethod<bool>('usbPermission', {'id': id}) ?? false;

  Future<void> _connect() async {
    if (!supported) throw StateError('Direct printing requires Android.');
    final device = settings.defaultDevice;
    if (device == null) {
      throw StateError('Select a default printer in Printer Settings.');
    }
    if (_connectedKey == _key && state == PrinterConnectionState.connected) {
      return;
    }
    _state(PrinterConnectionState.connecting);
    await _transport.connect(device, settings);
    _connectedKey = _key;
    _state(PrinterConnectionState.connected);
  }

  Future<bool> connect() => _queue(() async {
        try {
          await _connect();
          return true;
        } catch (e) {
          _connectedKey = null;
          _state(PrinterConnectionState.error, _message(e));
          return false;
        }
      });
  Future<void> disconnect() => _queue(() async {
        _reconnectTimer?.cancel();
        try {
          if (supported) await _transport.disconnect();
        } finally {
          _connectedKey = null;
          _state(PrinterConnectionState.disconnected);
        }
      });
  String _message(Object e) => e is PlatformException
      ? e.message ?? e.code
      : e is StateError
          ? e.message
          : '$e';

  Future<bool> printBytes(Uint8List bytes,
          {int? saleId, bool reconnect = false}) =>
      _queue(() async {
        try {
          if (state != PrinterConnectionState.connected ||
              _connectedKey != _key) {
            if (!settings.autoReconnect && !reconnect) {
              throw StateError(
                  'Printer disconnected. Connect in Printer Settings.');
            }
            await _connect();
          }
          await _transport.write(bytes);
          if (failedSaleId == saleId) failedSaleId = null;
          _state(PrinterConnectionState.connected);
          return true;
        } catch (e) {
          _connectedKey = null;
          if (saleId != null) failedSaleId = saleId;
          _state(PrinterConnectionState.error, _message(e));
          return false;
        }
      });
  Future<bool> printReceipt(Receipt receipt, {bool reconnect = false}) async {
    if (settings.profile != PrinterProfile.escPos) {
      failedSaleId = receipt.sale.id;
      _state(PrinterConnectionState.error,
          'This profile needs a TSPL or CPCL renderer. Select ESC/POS for receipt printing.');
      return false;
    }
    return printBytes(EscPosReceiptBuilder(settings).build(receipt),
        saleId: receipt.sale.id, reconnect: reconnect);
  }

  Future<bool> testPrint() async {
    if (settings.profile != PrinterProfile.escPos) {
      _state(PrinterConnectionState.error, 'Select ESC/POS to run this test.');
      return false;
    }
    return printBytes(EscPosReceiptBuilder(settings).testPrint());
  }

  /// Queue the pulse after any pending receipt write. A failed pulse is never
  /// resent automatically because the printer may already have received it.
  Future<bool> openDrawer({int? saleId, bool reconnect = false}) =>
      _queue(() async {
        try {
          if (state != PrinterConnectionState.connected ||
              _connectedKey != _key) {
            if (!settings.autoReconnect && !reconnect) {
              throw StateError(
                  'Connect the printer before opening the drawer.');
            }
            await _connect();
          }
          await Future<void>.delayed(const Duration(milliseconds: 75));
          await _transport.kickDrawer(pin: settings.drawerPin);
          if (saleId != null && failedDrawerSaleId == saleId) {
            failedDrawerSaleId = null;
          }
          if (failedDrawerSaleId == null) drawerError = null;
          return true;
        } catch (e) {
          _connectedKey = null;
          drawerError = _message(e);
          if (saleId != null) failedDrawerSaleId = saleId;
          _state(PrinterConnectionState.error, drawerError);
          return false;
        }
      });

  void dismissDrawerFailure() {
    failedDrawerSaleId = null;
    drawerError = null;
    notifyListeners();
  }

  void dismissFailure() {
    failedSaleId = null;
    notifyListeners();
  }

  void reportFailure(int id, String message) {
    failedSaleId = id;
    _state(PrinterConnectionState.error, message);
  }
}
