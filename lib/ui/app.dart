import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../state/app_model.dart';
import '../state/update_controller.dart';
import 'calendar_page.dart';
import 'onboarding.dart';
import 'medicines_page.dart';
import 'palette.dart';
import 'patterns_page.dart';
import 'settings_page.dart';
import 'today_page.dart';

class MareaApp extends StatefulWidget {
  const MareaApp({super.key, required this.model, required this.updates});

  final AppModel model;
  final UpdateController updates;

  @override
  State<MareaApp> createState() => _MareaAppState();
}

class _MareaAppState extends State<MareaApp> {
  // The day may have changed while the app was in the background.
  late final _listener = AppLifecycleListener(onResume: widget.model.refresh);

  @override
  void initState() {
    super.initState();
    _listener;
  }

  Timer? _hour;

  /// The night can start or end with the app open.
  void _wakeAtNextHour(AppModel model) {
    _hour?.cancel();
    if (!model.settings.night) return;
    final now = model.now;
    final next = DateTime(now.year, now.month, now.day, now.hour + 1);
    _hour = Timer(next.difference(now), () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _hour?.cancel();
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppScope(
    model: widget.model,
    child: Builder(
      builder: (context) {
        final model = AppScope.of(context);
        final settings = model.settings;
        final palette = model.palette;
        _wakeAtNextHour(model);
        return MaterialApp(
          title: 'Marea',
          debugShowCheckedModeBanner: false,
          theme: palette.theme,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: palette.dark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarColor: palette.surface,
              systemNavigationBarIconBrightness: palette.dark
                  ? Brightness.light
                  : Brightness.dark,
            ),
            child: child!,
          ),
          home: settings.onboarded
              ? Shell(updates: widget.updates)
              : const Onboarding(),
        );
      },
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.updates});

  final UpdateController updates;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _page = 0;

  void _open(int page) => setState(() => _page = page);

  void _openSettings() {
    final updates = widget.updates;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => SettingsPage(updates: updates)),
    );
    updates.loadInstalled();
    // The only thing that uses the internet, and only when she comes here.
    if (updates.available == null) updates.check();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _open(0);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: switch (_page) {
            0 => TodayPage(
              onSettings: _openSettings,
              onMedicines: () => _open(2),
            ),
            1 => const CalendarPage(),
            2 => const MedicinesPage(),
            _ => const PatternsPage(),
          },
        ),
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: colors.surface,
            indicatorColor: colors.soft,
            surfaceTintColor: Colors.transparent,
            iconTheme: WidgetStateProperty.resolveWith(
              (s) => IconThemeData(
                color: s.contains(WidgetState.selected)
                    ? colors.deep
                    : colors.muted,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (s) => TextStyle(
                fontSize: 13,
                color: s.contains(WidgetState.selected)
                    ? colors.deep
                    : colors.muted,
                fontWeight: s.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _page,
            onDestinationSelected: _open,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.waves), label: 'Hoy'),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                label: 'Calendario',
              ),
              NavigationDestination(
                icon: Icon(Icons.medication_outlined),
                label: 'Pastillas',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart),
                label: 'Patrones',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
