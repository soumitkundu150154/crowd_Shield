import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/home_shell.dart';
import 'screens/language_select_screen.dart';
import 'state/app_state.dart';

void main() {
  runApp(const CrowdShieldCitizenApp());
}

class CrowdShieldCitizenApp extends StatelessWidget {
  const CrowdShieldCitizenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState()..bootstrap(),
      child: MaterialApp(
        title: 'CrowdShield',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF2E7D32),
          useMaterial3: true,
        ),
        home: const _Root(),
      ),
    );
  }
}

class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  bool _forceHome = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();

    // Language picked once, first launch only; after that we go straight
    // to the map. Language can still be changed later from the app bar.
    if (app.languageCode == null && !_forceHome) {
      return LanguageSelectScreen(onDone: () => setState(() => _forceHome = true));
    }
    return const HomeShell();
  }
}
