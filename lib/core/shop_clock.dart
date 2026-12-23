import 'dart:io';
import 'dart:math';

import 'supabase_config.dart';

/// Uses the server's clock so an incorrectly set tablet date cannot hide sales.
class ShopClock {
  static DateTime? _serverTime;
  static final Stopwatch _elapsed = Stopwatch();
  static Future<bool>? _syncing;

  static bool get synced => _serverTime != null;

  static DateTime now() =>
      _serverTime?.add(_elapsed.elapsed) ?? DateTime.now().toUtc();

  static Future<bool> sync() => _syncing ??= _sync().whenComplete(() {
        _syncing = null;
      });

  static Future<bool> _sync() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse('$supabaseUrl/auth/v1/health').replace(
        queryParameters: {'_': Random.secure().nextInt(1 << 32).toString()},
      );
      final request =
          await client.getUrl(uri).timeout(const Duration(seconds: 8));
      request.headers.set('apikey', supabasePublishableKey);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response =
          await request.close().timeout(const Duration(seconds: 8));
      final date = response.headers.value('date');
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          date == null) {
        return false;
      }
      _serverTime = HttpDate.parse(date).toUtc();
      _elapsed
        ..reset()
        ..start();
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
