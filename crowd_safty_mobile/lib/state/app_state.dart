import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/local_store.dart';
import '../services/ws_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api = ApiService();
  final LocalStore store = LocalStore();
  final PublicWsService ws = PublicWsService();
  final _uuid = const Uuid();

  String? languageCode; // null until picked on first launch
  (double, double)? myLocation; // normalized 0-1 on the venue map
  VenueSnapshot venue = const VenueSnapshot(exists: false);
  WsStatus wsStatus = WsStatus.connecting;
  List<AlertItem> alerts = [];
  bool loadingVenue = true;
  String? venueError;

  StreamSubscription? _wsSub;
  StreamSubscription? _statusSub;
  Timer? _pollTimer;

  Future<void> bootstrap() async {
    languageCode = await store.getLanguage();
    myLocation = await store.getLocation();
    alerts = await store.getAlerts();
    notifyListeners();

    await refreshVenue();
    _startPollFallback();

    _statusSub = ws.status.listen((s) {
      wsStatus = s;
      notifyListeners();
    });
    _wsSub = ws.updates.listen(_onZoneUpdate);
    ws.connect();
  }

  Future<void> setLanguage(String code) async {
    languageCode = code;
    await store.setLanguage(code);
    notifyListeners();
  }

  Future<void> setMyLocation(double x, double y) async {
    myLocation = (x, y);
    await store.setLocation(x, y);
    notifyListeners();
  }

  Future<void> refreshVenue() async {
    try {
      loadingVenue = true;
      venueError = null;
      notifyListeners();
      venue = await api.fetchVenue();
      _syncAlertsFromVenue(venue);
    } catch (e) {
      venueError = e.toString();
    } finally {
      loadingVenue = false;
      notifyListeners();
    }
  }

  void _syncAlertsFromVenue(VenueSnapshot snapshot) {
    if (!snapshot.exists || snapshot.zones.isEmpty) return;

    bool updated = false;
    for (final z in snapshot.zones) {
      final level = z.risk.level.toUpperCase();
      final zoneName = z.name.isNotEmpty ? z.name : 'Zone ${z.id}';
      
      // We log alerts for HIGH and MEDIUM risk zones, or all active zones
      if (level == 'HIGH' || level == 'MEDIUM') {
        final msg = _defaultRiskMessage(zoneName, level);
        final alreadyLogged = alerts.any(
          (a) => a.zoneName == zoneName && a.riskLevel == level,
        );
        if (!alreadyLogged) {
          final item = AlertItem(
            id: _uuid.v4(),
            zoneName: zoneName,
            riskLevel: level,
            message: msg,
            time: DateTime.now(),
          );
          alerts = [item, ...alerts];
          store.addAlert(item);
          updated = true;
        }
      }
    }
    if (updated) {
      notifyListeners();
    }
  }

  void _startPollFallback() {
    // Belt-and-suspenders: even with the websocket, periodically re-pull
    // the full snapshot so a missed frame (app backgrounded, brief drop)
    // can't leave a zone showing a stale color indefinitely.
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 15000),
      (_) => refreshVenue(),
    );
  }

  void _onZoneUpdate(ZoneUpdate u) {
    // Update the live zone list in place.
    final zones = venue.zones
        .map((z) => z.id == u.cameraId ? z.copyWith(risk: u.risk) : z)
        .toList();
    venue = VenueSnapshot(
      exists: venue.exists,
      venueId: venue.venueId,
      venueName: venue.venueName,
      mapImageUrl: venue.mapImageUrl,
      zones: zones,
    );

    final zoneName = u.cameraName.isNotEmpty ? u.cameraName : 'Zone ${u.cameraId}';
    final msg = u.textFor(languageCode ?? 'en') ?? _defaultRiskMessage(zoneName, u.risk.level);

    final item = AlertItem(
      id: _uuid.v4(),
      zoneName: zoneName,
      riskLevel: u.risk.level.toUpperCase(),
      message: msg,
      time: DateTime.now(),
    );
    alerts = [item, ...alerts];
    store.addAlert(item);

    notifyListeners();
  }

  String _defaultRiskMessage(String zoneName, String riskLevel) {
    final lang = languageCode ?? 'en';
    final level = riskLevel.toUpperCase();
    if (level == 'HIGH') {
      switch (lang) {
        case 'hi':
          return '$zoneName में उच्च भीड़ का खतरा दर्ज किया गया है।';
        case 'bn':
          return '$zoneName-এ উচ্চ জনসমাগমের ঝুঁকি সনাক্ত হয়েছে।';
        case 'ta':
          return '$zoneName இல் அதிக கூட்டம் அபாயம் கண்டறியப்பட்டது.';
        case 'es':
          return 'Riesgo de alta multitud detectado en $zoneName.';
        default:
          return 'High crowd risk detected at $zoneName. Use caution.';
      }
    } else if (level == 'MEDIUM') {
      switch (lang) {
        case 'hi':
          return '$zoneName में मध्यम भीड़ बढ़ रही है।';
        case 'bn':
          return '$zoneName-এ মাঝারি জনসমাগম বাড়ছে।';
        case 'ta':
          return '$zoneName இல் மிதமான கூட்டம் காணப்படுகிறது.';
        case 'es':
          return 'Aumento moderado de multitud en $zoneName.';
        default:
          return 'Moderate crowd density observed at $zoneName.';
      }
    } else {
      switch (lang) {
        case 'hi':
          return '$zoneName में स्थिति सामान्य है।';
        case 'bn':
          return '$zoneName-এর অবস্থা স্বাভাবিক।';
        case 'ta':
          return '$zoneName இல் நிலைமை இயல்பாக உள்ளது.';
        case 'es':
          return 'Situación normal en $zoneName.';
        default:
          return 'Normal crowd conditions at $zoneName.';
      }
    }
  }

  /// The zone closest to the citizen's tapped location, if they've set one.
  Zone? get myZone {
    if (myLocation == null || venue.zones.isEmpty) return null;
    final (mx, my) = myLocation!;
    Zone? nearest;
    double best = double.infinity;
    for (final z in venue.zones) {
      final d = (z.x - mx) * (z.x - mx) + (z.y - my) * (z.y - my);
      if (d < best) {
        best = d;
        nearest = z;
      }
    }
    return nearest;
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _statusSub?.cancel();
    _pollTimer?.cancel();
    ws.dispose();
    super.dispose();
  }
}
