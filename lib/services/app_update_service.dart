import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android updates are distributed as signed GitHub Release APKs.
class AppUpdateService {
  static const _channel = MethodChannel('boom_parak/updates');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<AppRelease> check() async {
    final data = await _channel.invokeMapMethod<String, dynamic>('check');
    if (data == null) throw const FormatException('Invalid release response.');
    return AppRelease(
      installedVersion: data['installedVersion'] as String,
      tag: data['tag'] as String,
      notes: data['notes'] as String,
      hasApk: data['hasApk'] as bool,
    );
  }

  Future<String?> install(String tag) =>
      _channel.invokeMethod<String>('install', {'tag': tag});
}

class AppRelease {
  final String installedVersion;
  final String tag;
  final String notes;
  final bool hasApk;

  const AppRelease({
    required this.installedVersion,
    required this.tag,
    required this.notes,
    required this.hasApk,
  });

  bool get isNewer => compareReleaseVersions(tag, installedVersion) > 0;
}

/// Compares stable release versions in the form v1.2.3 or 1.2.3.
int compareReleaseVersions(String first, String second) {
  List<int> parse(String value) {
    final match =
        RegExp(r'^v?(\d+)\.(\d+)\.(\d+)(?:\+\d+)?$').firstMatch(value.trim());
    if (match == null) {
      throw const FormatException('Expected a version such as v1.1.0.');
    }
    return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  }

  final a = parse(first);
  final b = parse(second);
  for (var i = 0; i < 3; i++) {
    final comparison = a[i].compareTo(b[i]);
    if (comparison != 0) return comparison;
  }
  return 0;
}
