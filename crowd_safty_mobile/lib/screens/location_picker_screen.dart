import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import '../config.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

/// Full-screen map tap-to-pick, used both for onboarding "my location" and
/// for adjusting the pin when filing an incident report.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  double? _x, _y;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    final loc = context.read<AppState>().myLocation;
    if (loc != null) {
      _x = loc.$1;
      _y = loc.$2;
    }
  }

  Future<void> _useGps() async {
    setState(() => _locating = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw Exception('Location services disabled');
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        throw Exception('Location permission denied');
      }
      final pos = await Geolocator.getCurrentPosition();
      // Map the phone's lat/lng into normalized 0-1 map-image coordinates
      // using the venue's configured geo bounds (see AppConfig).
      final nx = (pos.longitude - AppConfig.venueTopLeftLng!) /
          (AppConfig.venueBottomRightLng! - AppConfig.venueTopLeftLng!);
      final ny = (pos.latitude - AppConfig.venueTopLeftLat!) /
          (AppConfig.venueBottomRightLat! - AppConfig.venueTopLeftLat!);
      setState(() {
        _x = nx.clamp(0.0, 1.0);
        _y = ny.clamp(0.0, 1.0);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');

    return Scaffold(
      appBar: AppBar(title: Text(s.tapToSetLocation)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(s.tapMapInstruction, textAlign: TextAlign.center),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AspectRatio(
                aspectRatio: 1.15,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      onTapUp: (details) {
                        final box = context.findRenderObject() as RenderBox;
                        final local = box.globalToLocal(details.globalPosition);
                        setState(() {
                          _x = (local.dx / constraints.maxWidth).clamp(0.0, 1.0);
                          _y = (local.dy / constraints.maxHeight).clamp(0.0, 1.0);
                        });
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              color: const Color(0xFFEDEDED),
                              child: app.venue.mapImageUrl != null
                                  ? Image.network(app.api.mapImageUrl, fit: BoxFit.contain)
                                  : null,
                            ),
                          ),
                          if (_x != null && _y != null)
                            Positioned(
                              left: _x! * constraints.maxWidth - 14,
                              top: _y! * constraints.maxHeight - 28,
                              child: const Icon(Icons.location_pin, size: 28, color: Colors.blue),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          if (AppConfig.gpsModeAvailable)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                onPressed: _locating ? null : _useGps,
                icon: _locating
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.gps_fixed),
                label: Text(s.useMyGps),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _x == null
                    ? null
                    : () async {
                        await app.setMyLocation(_x!, _y!);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                child: Text(s.continueLabel),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
