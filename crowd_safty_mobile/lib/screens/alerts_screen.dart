import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/risk_style.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');

    if (app.alerts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.notifications_none, size: 48, color: Colors.grey),
              const SizedBox(height: 16),
              Text(s.noAlertsYet, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    final timeFmt = DateFormat('MMM d, HH:mm');
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: app.alerts.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final a = app.alerts[i];
        final color = RiskStyle.color(a.riskLevel);
        return ListTile(
          leading: Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          title: Text(
            '${a.zoneName} — ${RiskStyle.label(a.riskLevel, s)}',
            style: TextStyle(fontWeight: FontWeight.w600, color: color),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (a.message != null && a.message!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 4),
                  child: Text(a.message!),
                ),
              Text(timeFmt.format(a.time), style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        );
      },
    );
  }
}
