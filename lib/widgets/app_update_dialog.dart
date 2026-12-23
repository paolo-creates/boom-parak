import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_update_service.dart';

Future<void> showAppUpdateDialog(BuildContext context) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AppUpdateDialog(),
    );

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({super.key});

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  final _service = AppUpdateService();
  AppRelease? _release;
  String? _message;
  bool _busy = true;
  bool _installing = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  String _error(Object error) {
    if (error is PlatformException) {
      return error.message ?? 'The update request failed.';
    }
    if (error is FormatException) return error.message;
    return 'Could not reach GitHub. Check your internet connection and try again.';
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _release = null;
      _message = null;
    });
    try {
      final release = await _service.check();
      // Validate both version strings before presenting the release.
      final newer = release.isNewer;
      if (!mounted) return;
      setState(() {
        _release = release;
        _message = !newer
            ? 'You are using the latest version.'
            : !release.hasApk
                ? 'The latest release does not contain the Android APK yet.'
                : 'A new version is available.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = _error(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _install() async {
    final release = _release;
    if (release == null) return;
    setState(() {
      _busy = true;
      _installing = true;
      _message = null;
    });
    try {
      final status = await _service.install(release.tag);
      if (!mounted) return;
      setState(() {
        _message = status == 'permissionRequired'
            ? 'Allow installation from this app in Android settings, then return and tap Update again.'
            : 'Android’s installer is open. Confirm the installation there.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = _error(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _installing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final release = _release;
    final canUpdate = release != null && release.isNewer && release.hasApk;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('App updates'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(_installing
                      ? 'Downloading and verifying APK…'
                      : 'Checking GitHub…'),
                ] else ...[
                  if (release != null) ...[
                    Text('Installed: ${release.installedVersion}'),
                    Text('Latest release: ${release.tag}'),
                    const SizedBox(height: 12),
                  ],
                  if (_message != null) Text(_message!),
                  if (canUpdate && release.notes.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Release notes',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(release.notes),
                  ],
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          if (canUpdate)
            FilledButton(
                onPressed: _busy ? null : _install, child: const Text('Update'))
          else
            FilledButton(
                onPressed: _busy ? null : _check,
                child: const Text('Check again')),
        ],
      ),
    );
  }
}
