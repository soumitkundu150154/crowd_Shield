import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../services/ws_service.dart';
import '../state/app_state.dart';
import '../widgets/risk_style.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');

    if (app.loadingVenue && !app.venue.exists) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!app.venue.exists) {
      return _MessageState(
        icon: Icons.map_outlined,
        text: app.venueError ?? s.noVenueYet,
        onRetry: app.refreshVenue,
      );
    }

    final myZone = app.myZone;

    return RefreshIndicator(
      onRefresh: app.refreshVenue,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _ConnectionBar(status: app.wsStatus, s: s),
          if (myZone != null) _MyZoneBanner(zone: myZone, s: s),
          Padding(
            padding: const EdgeInsets.all(16),
            child: AspectRatio(
              aspectRatio: 1.15,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          color: const Color(0xFFEDEDED),
                          child: Image.network(
                            app.api.mapImageUrl,
                            fit: BoxFit.contain,
                            loadingBuilder: (c, child, progress) => progress == null
                                ? child
                                : const Center(child: CircularProgressIndicator()),
                            errorBuilder: (c, e, st) => const Center(
                              child: Icon(Icons.broken_image_outlined, size: 48, color: Colors.grey),
                            ),
                          ),
                        ),
                      ),
                      ...app.venue.zones.map((z) => _ZoneMarker(
                            zone: z,
                            left: z.x * constraints.maxWidth,
                            top: z.y * constraints.maxHeight,
                          )),
                      if (app.myLocation != null)
                        _MyLocationDot(
                          left: app.myLocation!.$1 * constraints.maxWidth,
                          top: app.myLocation!.$2 * constraints.maxHeight,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: _Legend(),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _ConnectionBar extends StatelessWidget {
  final WsStatus status;
  final AppStrings s;
  const _ConnectionBar({required this.status, required this.s});

  @override
  Widget build(BuildContext context) {
    final connected = status == WsStatus.connected;
    final label = connected
        ? s.live
        : (status == WsStatus.connecting ? s.connecting : s.reconnecting);
    final color = connected ? const Color(0xFF43A047) : Colors.grey;
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.08),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 8, height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}

class _MyZoneBanner extends StatelessWidget {
  final Zone zone;
  final AppStrings s;
  const _MyZoneBanner({required this.zone, required this.s});

  @override
  Widget build(BuildContext context) {
    final color = RiskStyle.color(zone.risk.level);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.place, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${s.yourZone}: ${zone.name} — ${RiskStyle.label(zone.risk.level, s)}',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoneMarker extends StatelessWidget {
  final Zone zone;
  final double left;
  final double top;
  const _ZoneMarker({required this.zone, required this.left, required this.top});

  @override
  Widget build(BuildContext context) {
    final color = RiskStyle.color(zone.risk.level);
    return Positioned(
      left: left - 16,
      top: top - 16,
      child: GestureDetector(
        onTap: () => showModalBottomSheet(
          context: context,
          builder: (_) => Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Text(zone.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
          ),
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  final double left;
  final double top;
  const _MyLocationDot({required this.left, required this.top});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left - 10,
      top: top - 10,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: Colors.blue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        );
    final s = AppStrings.of(context.watch<AppState>().languageCode ?? 'en');
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        dot(RiskStyle.color('LOW'), s.riskLow),
        dot(RiskStyle.color('MEDIUM'), s.riskMedium),
        dot(RiskStyle.color('HIGH'), s.riskHigh),
        dot(Colors.blue, 'You'),
      ],
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Future<void> Function() onRetry;
  const _MessageState({required this.icon, required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
