import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

/// Reads assets/safety_info.json — the venue manager fills this in once at
/// build time. There is no backend endpoint for this (it's explicitly
/// static, non-live content per the spec), so it ships as a bundled asset.
/// See README "Updating safety info" for how a manager edits it.
class SafetyInfoScreen extends StatefulWidget {
  const SafetyInfoScreen({super.key});

  @override
  State<SafetyInfoScreen> createState() => _SafetyInfoScreenState();
}

class _SafetyInfoScreenState extends State<SafetyInfoScreen> {
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/safety_info.json');
    setState(() => _data = jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context.watch<AppState>().languageCode ?? 'en');
    if (_data == null) return const Center(child: CircularProgressIndicator());

    final contacts = (_data!['emergency_contacts'] as List? ?? []);
    final exits = (_data!['nearest_exits'] as List? ?? []);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.emergencyContacts, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...contacts.map((c) => Card(
              child: ListTile(
                leading: const Icon(Icons.phone_outlined),
                title: Text(c['name']?.toString() ?? ''),
                subtitle: Text(c['number']?.toString() ?? ''),
              ),
            )),
        const SizedBox(height: 24),
        Text(s.nearestExits, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...exits.map((e) => Card(
              child: ListTile(
                leading: const Icon(Icons.exit_to_app),
                title: Text(e['name']?.toString() ?? ''),
                subtitle: e['note'] != null ? Text(e['note'].toString()) : null,
              ),
            )),
        const SizedBox(height: 24),
      ],
    );
  }
}
