import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

class ClockWarning extends StatelessWidget {
  const ClockWarning({super.key});

  @override
  Widget build(BuildContext context) {
    final failed = context.select<AppState, bool>((s) => s.clockSyncFailed);
    if (!failed) return const SizedBox.shrink();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Icon(Icons.schedule, size: 20),
        const SizedBox(width: 8),
        const Text(
            'Could not verify server time. Date filters may be inaccurate.'),
        TextButton(
          onPressed: () => context.read<AppState>().syncClockAndRefresh(),
          child: const Text('Retry'),
        ),
      ],
    );
  }
}
