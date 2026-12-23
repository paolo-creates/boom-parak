import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme.dart';
import '../services/app_update_service.dart';
import '../state/app_state.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/ui.dart';
import 'inventory/inventory_screen.dart';
import 'register/register_screen.dart';
import 'reports/reports_screen.dart';
import 'sales/sales_screen.dart';
import 'settings/print_failure_banner.dart';
import 'settings/drawer_failure_banner.dart';
import 'settings/settings_screen.dart';
import 'staff_account_dialog.dart';
import 'splash.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  bool _minTimePassed = false;
  final Set<int> _visited = {0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _minTimePassed = true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AppState>().syncClockAndRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget _screen(int i) {
    switch (i) {
      case 0:
        return const RegisterScreen();
      case 1:
        return const InventoryScreen();
      case 2:
        return const SalesScreen();
      default:
        return const ReportsScreen();
    }
  }

  Future<void> _createStaffAccount() async {
    final created = await showAppDialog<bool>(
      context,
      maxWidth: 560,
      builder: (_) => const StaffAccountDialog(),
    );
    if (created == true && mounted) toast(context, 'Staff account created.');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final ready = !s.loading && _minTimePassed;
    final size = MediaQuery.sizeOf(context);
    final compactNav =
        size.width < 720 || size.height > size.width || size.height < 500;
    _visited.add(s.tab);

    return Scaffold(
      backgroundColor: context.c.bg,
      body: Stack(children: [
        if (ready)
          SafeArea(
            child: Row(children: [
              if (!compactNav)
                _Rail(
                  index: s.tab,
                  onTap: s.goTo,
                  dark: s.dark,
                  onToggleDark: s.toggleDark,
                  isAdmin: s.isAdmin,
                  onCreateStaff: _createStaffAccount,
                ),
              Expanded(
                key: const ValueKey('screen-area'),
                child: Column(children: [
                  const PrintFailureBanner(),
                  const DrawerFailureBanner(),
                  Expanded(
                    child: Stack(fit: StackFit.expand, children: [
                      for (var i = 0; i < 4; i++)
                        if (_visited.contains(i))
                          Offstage(offstage: s.tab != i, child: _screen(i)),
                    ]),
                  ),
                  if (compactNav)
                    _BottomNav(
                      index: s.tab,
                      onTap: s.goTo,
                      dark: s.dark,
                      onToggleDark: s.toggleDark,
                      isAdmin: s.isAdmin,
                      onCreateStaff: _createStaffAccount,
                    ),
                ]),
              ),
            ]),
          ),
        IgnorePointer(
          ignoring: ready,
          child: AnimatedOpacity(
            opacity: ready ? 0 : 1,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOut,
            child: SplashLayer(loaded: !s.loading),
          ),
        ),
      ]),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final bool dark;
  final VoidCallback onToggleDark;
  final bool isAdmin;
  final VoidCallback onCreateStaff;
  const _BottomNav(
      {required this.index,
      required this.onTap,
      required this.dark,
      required this.onToggleDark,
      required this.isAdmin,
      required this.onCreateStaff});

  static const _items = [
    (Icons.calculate_outlined, 'Register'),
    (Icons.inventory_2_outlined, 'Stockroom'),
    (Icons.receipt_long_outlined, 'Sales'),
    (Icons.bar_chart_rounded, 'Reports'),
  ];

  Future<void> _signOut() => Supabase.instance.client.auth.signOut();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
          color: c.surface, border: Border(top: BorderSide(color: c.border))),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Row(children: [
        for (var i = 0; i < _items.length; i++)
          Expanded(
              child: InkWell(
            onTap: () => onTap(i),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_items[i].$1,
                      size: 22, color: i == index ? c.accent : c.muted),
                  const SizedBox(height: 3),
                  Text(_items[i].$2,
                      style: sans(11,
                          w: FontWeight.w600,
                          color: i == index ? c.accent : c.muted)),
                ])),
          )),
        PopupMenuButton<String>(
          tooltip: 'More options',
          icon: Icon(Icons.more_horiz_rounded, color: c.muted),
          onSelected: (action) {
            if (action == 'theme') onToggleDark();
            if (action == 'staff') onCreateStaff();
            if (action == 'updates') showAppUpdateDialog(context);
            if (action == 'settings') {
              Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen()));
            }
            if (action == 'signout') _signOut();
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'settings', child: Text('Settings')),
            PopupMenuItem(
                value: 'theme', child: Text(dark ? 'Light mode' : 'Dark mode')),
            if (isAdmin)
              const PopupMenuItem(
                  value: 'staff', child: Text('Create staff account')),
            if (AppUpdateService.supported)
              const PopupMenuItem(
                  value: 'updates', child: Text('Check for updates')),
            const PopupMenuItem(value: 'signout', child: Text('Sign out')),
          ],
        ),
      ]),
    );
  }
}

class _Rail extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final bool dark;
  final VoidCallback onToggleDark;
  final bool isAdmin;
  final VoidCallback onCreateStaff;
  const _Rail({
    required this.index,
    required this.onTap,
    required this.dark,
    required this.onToggleDark,
    required this.isAdmin,
    required this.onCreateStaff,
  });

  static const _items = [
    (Icons.calculate_outlined, 'Register'),
    (Icons.inventory_2_outlined, 'Stockroom'),
    (Icons.receipt_long_outlined, 'Sales'),
    (Icons.bar_chart_rounded, 'Reports'),
  ];

  Future<void> _signOut() => Supabase.instance.client.auth.signOut();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: context.u(100),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.border)),
      ),
      child: Column(children: [
        SizedBox(height: context.u(16)),
        LogoTile(size: context.u(58)),
        const SizedBox(height: 6),
        Text('BOOM PARAK',
            style: sans(11, w: FontWeight.w800, color: c.accent, ls: .6)),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < _items.length; i++)
                  _RailItem(
                    icon: _items[i].$1,
                    label: _items[i].$2,
                    selected: i == index,
                    onTap: () => onTap(i),
                  ),
              ]),
            ),
          ),
        ),
        Tooltip(
          message: dark ? 'Switch to light mode' : 'Switch to dark mode',
          child: Material(
            color: c.surfaceAlt,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: c.border),
            ),
            child: InkWell(
              onTap: onToggleDark,
              child: SizedBox(
                width: context.u(46),
                height: context.u(46),
                child: Icon(
                  dark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                  size: context.u(22),
                  color: dark ? c.warn : c.muted,
                ),
              ),
            ),
          ),
        ),
        if (isAdmin)
          IconButton(
            tooltip: 'Create staff account',
            onPressed: onCreateStaff,
            icon: Icon(Icons.person_add_alt_1_rounded,
                size: context.u(22), color: c.muted),
          ),
        if (AppUpdateService.supported)
          IconButton(
            tooltip: 'Check for updates',
            onPressed: () => showAppUpdateDialog(context),
            icon: Icon(Icons.system_update_alt_rounded,
                size: context.u(22), color: c.muted),
          ),
        IconButton(
          tooltip: 'Settings',
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
          icon: Icon(Icons.settings_outlined,
              size: context.u(22), color: c.muted),
        ),
        const SizedBox(height: 14),
        IconButton(
          tooltip: 'Sign out',
          onPressed: _signOut,
          icon: Icon(Icons.logout_rounded, size: context.u(22), color: c.muted),
        ),
        SizedBox(height: context.u(14)),
      ]),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _RailItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = selected ? c.accent : c.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: selected ? c.accentSoft : Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side:
              BorderSide(color: selected ? c.accentBorder : Colors.transparent),
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: context.u(80),
            height: context.u(68),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: context.u(26), color: color),
              const SizedBox(height: 5),
              Text(label,
                  style: sans(12,
                      w: selected ? FontWeight.w700 : FontWeight.w600,
                      color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}
