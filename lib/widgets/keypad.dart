import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Big on-screen number pad. Emits '0'-'9', '.', or 'back'.
class NumPad extends StatelessWidget {
  final void Function(String key) onKey;
  const NumPad({super.key, required this.onKey});

  static const _rows = [
    ['7', '8', '9'],
    ['4', '5', '6'],
    ['1', '2', '3'],
    ['.', '0', 'back'],
  ];

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _Key(label: row[i], onKey: onKey)),
                ],
              ]),
            ),
        ],
      );
}

class _Key extends StatelessWidget {
  final String label;
  final void Function(String) onKey;
  const _Key({required this.label, required this.onKey});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        onTap: () => onKey(label),
        child: SizedBox(
          height: context.u(52),
          child: Center(
            child: label == 'back'
                ? Icon(Icons.backspace_outlined, size: context.u(22))
                : Text(label, style: mono(22, w: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}
