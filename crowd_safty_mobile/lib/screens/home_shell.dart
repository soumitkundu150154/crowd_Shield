import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import 'alerts_screen.dart';
import 'language_select_screen.dart';
import 'location_picker_screen.dart';
import 'map_screen.dart';
import 'report_incident_screen.dart';
import 'safety_info_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // First launch, no location yet: nudge the citizen to set it once,
    // right after they land on the map — this is what personalizes alerts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final app = context.read<AppState>();
      if (app.myLocation == null) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');

    final titles = [s.liveMap, s.alerts, s.report, s.safetyInfo];
    final screens = [
      const MapScreen(),
      const AlertsScreen(),
      const ReportIncidentScreen(),
      const SafetyInfoScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          IconButton(
            icon: const Icon(Icons.language),
            tooltip: s.changeLanguage,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LanguageSelectScreen(onDone: () => Navigator.of(context).pop()),
              ),
            ),
          ),
        ],
      ),
      body: screens[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.map_outlined), selectedIcon: const Icon(Icons.map), label: s.liveMap),
          NavigationDestination(icon: const Icon(Icons.notifications_outlined), selectedIcon: const Icon(Icons.notifications), label: s.alerts),
          NavigationDestination(icon: const Icon(Icons.campaign_outlined), selectedIcon: const Icon(Icons.campaign), label: s.report),
          NavigationDestination(icon: const Icon(Icons.info_outline), selectedIcon: const Icon(Icons.info), label: s.safetyInfo),
        ],
      ),
    );
  }
}
