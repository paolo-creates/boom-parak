import 'package:flutter/material.dart';

import '../core/theme.dart';

/// White rounded surface with a hairline border.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;
  final Color? borderColor;
  final double borderWidth;

  const Panel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.color,
    this.radius = 16,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border, width: borderWidth),
      ),
      child: child,
    );
  }
}

/// A surface that ripples when tapped.
class TapCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final double borderWidth;

  const TapCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.radius = 16,
    this.padding = EdgeInsets.zero,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: color ?? c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: borderColor ?? c.border, width: borderWidth),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;
  final Color? fg;
  final double height;
  final double fontSize;
  final bool expand;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color,
    this.fg,
    this.height = 52,
    this.fontSize = 15,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onPressed != null;
    final bg = enabled
        ? (color ?? c.accent)
        : (color == null ? c.disabledAccent : c.surfaceAlt);
    final fgc = enabled
        ? (fg ?? c.onAccent)
        : (color == null ? tint(c.onAccent, .85) : c.faint);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: context.u(height),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.u(20)),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.u(fontSize + 6), color: fgc),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(fontSize, w: FontWeight.w700, color: fgc)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final bool expand;

  const SecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 52,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onPressed != null;
    final fgc = enabled ? c.text : c.faint;
    return Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.border, width: 1.2),
      ),
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: context.u(height),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: context.u(20)),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.u(20), color: fgc),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(15, w: FontWeight.w700, color: fgc)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small soft-red text button (for example "Restock").
class SoftButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const SoftButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.accentSoft,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: context.u(14), vertical: context.u(9)),
          child: Text(label,
              style: sans(13.5, w: FontWeight.w700, color: c.accent)),
        ),
      ),
    );
  }
}

/// Selectable chip. Selected = solid ink.
class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const Pill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fgc = selected ? c.onInk : c.text;
    return Material(
      color: selected ? c.ink : c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? c.ink : c.border, width: 1.2),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: context.u(18), vertical: context.u(11)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: context.u(18), color: fgc),
              const SizedBox(width: 7),
            ],
            Text(label, style: sans(14, w: FontWeight.w600, color: fgc)),
          ]),
        ),
      ),
    );
  }
}

enum TagKind { neutral, warn, danger, success, accent }

class Tag extends StatelessWidget {
  final String text;
  final TagKind kind;
  final bool isMono;
  const Tag(this.text,
      {super.key, this.kind = TagKind.neutral, this.isMono = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Color bg;
    Color fg;
    Color? border;
    switch (kind) {
      case TagKind.neutral:
        bg = c.surfaceAlt;
        fg = c.text;
        break;
      case TagKind.warn:
        bg = c.warnSoft;
        fg = c.warn;
        border = c.warnBorder;
        break;
      case TagKind.danger:
        bg = c.accentSoft;
        fg = c.accent;
        border = c.accentBorder;
        break;
      case TagKind.success:
        bg = c.successSoft;
        fg = c.success;
        break;
      case TagKind.accent:
        bg = c.accentSoft;
        fg = c.accent;
        border = c.accentBorder;
        break;
    }
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: context.u(10), vertical: context.u(4)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Text(text,
          style: isMono
              ? mono(12.5, w: FontWeight.w700, color: fg)
              : sans(12, w: FontWeight.w700, color: fg)),
    );
  }
}

class IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? fg;
  final double size;
  const IconBtn(
      {super.key,
      required this.icon,
      required this.onTap,
      this.tooltip,
      this.fg,
      this.size = 40});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.u(size);
    final btn = Material(
      color: c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
            width: s,
            height: s,
            child: Icon(icon, size: s * .52, color: fg ?? c.text)),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;
  const SearchField(
      {super.key,
      required this.controller,
      required this.onChanged,
      required this.hint});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        Icon(Icons.search_rounded, size: context.u(22), color: c.muted),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            cursorColor: c.accent,
            style: sans(15, w: FontWeight.w500),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: hint,
              hintStyle: sans(15, color: c.faint),
              contentPadding: EdgeInsets.symmetric(vertical: context.u(16)),
            ),
          ),
        ),
        if (controller.text.isNotEmpty)
          IconButton(
            onPressed: () {
              controller.clear();
              onChanged('');
            },
            icon: Icon(Icons.close_rounded, size: 20, color: c.muted),
          ),
      ]),
    );
  }
}

/// Page title block. With [bar] it sits in a white bar with a bottom border.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final Widget? trailing;
  final bool bar;
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.trailing,
    this.bar = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final heading =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(title, style: sans(28, w: FontWeight.w800)),
            if (badge != null) badge!,
          ]),
      if (subtitle != null) ...[
        const SizedBox(height: 3),
        Text(subtitle!, style: sans(14, color: c.muted)),
      ],
    ]);
    final content = LayoutBuilder(builder: (context, constraints) {
      if (constraints.maxWidth < 560) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          heading,
          if (trailing != null) ...[const SizedBox(height: 12), trailing!],
        ]);
      }
      return Row(children: [
        Expanded(child: heading),
        if (trailing != null) ...[const SizedBox(width: 16), trailing!],
      ]);
    });
    if (!bar) return content;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
          context.u(16),
          16,
          context.u(16)),
      child: content,
    );
  }
}

/// Small uppercase label used above values and in table headers.
class Label extends StatelessWidget {
  final String text;
  final TextAlign align;
  const Label(this.text, {super.key, this.align = TextAlign.left});

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      textAlign: align,
      style: sans(11.5, w: FontWeight.w700, color: context.c.muted, ls: .8));
}

class Hairline extends StatelessWidget {
  const Hairline({super.key});
  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: context.c.border);
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? buttonLabel;
  final VoidCallback? onPressed;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.buttonLabel,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: context.u(84),
            height: context.u(84),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              shape: BoxShape.circle,
              border: Border.all(color: c.border),
            ),
            child: Icon(icon, size: context.u(36), color: c.faint),
          ),
          const SizedBox(height: 18),
          Text(title,
              textAlign: TextAlign.center, style: sans(18, w: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: sans(14, h: 1.45, color: c.muted)),
          if (buttonLabel != null) ...[
            const SizedBox(height: 22),
            PrimaryButton(
                label: buttonLabel!,
                icon: Icons.add_rounded,
                onPressed: onPressed),
          ],
        ]),
      ),
    );
  }
}

/// Standard modal.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double maxWidth = 560,
  bool dismissible = true,
}) =>
    showDialog<T>(
      context: context,
      barrierDismissible: dismissible,
      barrierColor: const Color(0x990F172A),
      builder: (ctx) {
        final c = ctx.c;
        return Dialog(
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding:
              EdgeInsets.all(MediaQuery.sizeOf(ctx).width < 600 ? 12 : 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: c.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: builder(ctx),
          ),
        );
      },
    );

void toast(BuildContext context, String msg, {bool error = false}) {
  final c = context.c;
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    width: (MediaQuery.sizeOf(context).width - 32).clamp(1.0, 480.0).toDouble(),
    elevation: 0,
    backgroundColor: error ? c.accent : const Color(0xFF0F172A),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    duration: const Duration(seconds: 3),
    content: Row(children: [
      Icon(error ? Icons.error_outline_rounded : Icons.check_circle_rounded,
          color: error ? Colors.white : const Color(0xFF34D399)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(msg,
            style: sans(14.5, w: FontWeight.w600, color: Colors.white)),
      ),
    ]),
  ));
}

/// Arranges summary cards in two columns on narrow screens.
class AdaptiveStats extends StatelessWidget {
  final List<Widget> children;
  const AdaptiveStats({super.key, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 700) {
          return Row(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              Expanded(child: children[i]),
            ],
          ]);
        }
        final width = (box.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final child in children) SizedBox(width: width, child: child),
        ]);
      });
}

/// Stacks search and filters when horizontal space is limited.
class AdaptiveFilters extends StatelessWidget {
  final Widget search;
  final Widget filters;
  const AdaptiveFilters(
      {super.key, required this.search, required this.filters});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 700) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                search,
                const SizedBox(height: 12),
                filters,
              ]);
        }
        return Row(children: [
          SizedBox(width: 320, child: search),
          const SizedBox(width: 16),
          Expanded(child: filters),
        ]);
      });
}
