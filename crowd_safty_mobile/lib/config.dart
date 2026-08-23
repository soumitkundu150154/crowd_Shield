/// Central place to point the app at your CrowdShield backend.
///
/// The backend (main.py) is a single-venue FastAPI server. Update these
/// two values to match wherever it's running/reachable from the phone:
///   - Same machine + Android emulator -> http://10.0.2.2:8000
///   - Same machine + iOS simulator    -> http://127.0.0.1:8000
///   - Real device on same Wi-Fi       -> http://<your-computer-LAN-IP>:8000
///   - Deployed server                 -> https://your-domain.com
class AppConfig {
  // No trailing slash.
  static const String apiBaseUrl = String.fromEnvironment(
    'CROWDSHIELD_API_BASE',
    defaultValue: 'http://10.27.119.186:8000',
  );

  static String get wsPublicUrl {
    final wsBase = apiBaseUrl.replaceFirst('http', 'ws');
    return '$wsBase/ws/public';
  }

  /// Poll fallback interval if the websocket is down (ms).
  static const int venuePollFallbackMs = 15000;

  /// Base delay for websocket reconnect backoff (ms). Doubles each retry,
  /// capped at maxReconnectDelayMs.
  static const int reconnectBaseDelayMs = 1000;
  static const int maxReconnectDelayMs = 20000;

  /// If a venue is outdoors and the operator has mapped the map image to
  /// real-world coordinates, set these four bounds (lat/lng of the map
  /// image's top-left and bottom-right corners) to enable GPS-based
  /// "my location". The current backend doesn't store these yet (venue
  /// cameras are only in normalized 0-1 map coordinates), so this stays
  /// null and the app falls back to tap-to-set — see README "GPS mode".
  static const double? venueTopLeftLat = null;
  static const double? venueTopLeftLng = null;
  static const double? venueBottomRightLat = null;
  static const double? venueBottomRightLng = null;

  static bool get gpsModeAvailable =>
      venueTopLeftLat != null &&
      venueTopLeftLng != null &&
      venueBottomRightLat != null &&
      venueBottomRightLng != null;
}
