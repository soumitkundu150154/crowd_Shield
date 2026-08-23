import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

class LanguageSelectScreen extends StatefulWidget {
  final VoidCallback onDone;
  const LanguageSelectScreen({super.key, required this.onDone});

  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}

class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  String _selected = 'en';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(_selected);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(Icons.shield_outlined, size: 64, color: Color(0xFF2E7D32)),
              const SizedBox(height: 16),
              Text(
                s.chooseLanguage,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              ...supportedLanguages.map((lang) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: _selected == lang.code
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                      ),
                      onPressed: () => setState(() => _selected = lang.code),
                      child: Text(lang.label, style: const TextStyle(fontSize: 18)),
                    ),
                  )),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: () async {
                  await context.read<AppState>().setLanguage(_selected);
                  widget.onDone();
                },
                child: Text(s.continueLabel, style: const TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
