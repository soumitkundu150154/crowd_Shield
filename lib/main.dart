import 'package:flutter/material.dart';
import 'models/venue_models.dart';
import 'services/api_service.dart';
import 'screens/venue_setup_screen.dart';
import 'screens/camera_plot_screen.dart';
import 'screens/dashboard_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const CrowdShieldApp());
}

class CrowdShieldApp extends StatelessWidget {
  const CrowdShieldApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CrowdShield Control Room',
      debugShowCheckedModeBanner: false,
      theme: crowdShieldTheme(),
      home: const _StartupGate(),
    );
  }
}

/// Checks the backend for existing venue config on launch. A venue manager
/// only reaches the main dashboard once a map has been uploaded AND at
/// least one camera has been plotted — otherwise they're routed into the
/// setup flow first, picking up wherever they left off.
class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  final _api = ApiService();
  late Future<VenueConfig?> _future;

  @override
  void initState() {
    super.initState();
    _future = _api.getVenue();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<VenueConfig?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final venue = snapshot.data;
        if (venue == null) {
          return const VenueSetupScreen();
        }
        if (venue.cameras.isEmpty) {
          return CameraPlotScreen(venue: venue);
        }
        return DashboardScreen(venue: venue);
      },
    );
  }
}
