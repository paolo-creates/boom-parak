import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'ui.dart';

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = true,
}) async {
  final r = await showAppDialog<bool>(
    context,
    maxWidth: 480,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: sans(20, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(message, style: sans(14.5, h: 1.5, color: ctx.c.muted)),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            SecondaryButton(
                label: 'Cancel',
                height: 48,
                onPressed: () => Navigator.pop(ctx, false)),
            const SizedBox(width: 12),
            PrimaryButton(
              label: confirmLabel,
              height: 48,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ]),
        ],
      ),
    ),
  );
  return r ?? false;
}
