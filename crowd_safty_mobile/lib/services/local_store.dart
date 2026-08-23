import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

/// Everything the app remembers on-device: chosen language, tapped
/// location, and the locally-built alerts feed. Nothing here is synced to
/// the backend — the backend has no per-citizen account, by design.
class LocalStore {
  static const _kLanguage = 'cs_language';
  static const _kLocX = 'cs_loc_x';
  static const _kLocY = 'cs_loc_y';
  static const _kAlerts = 'cs_alerts_v1';
  static const int _maxAlerts = 200;

  Future<String?> getLanguage() async =>
      (await SharedPreferences.getInstance()).getString(_kLanguage);

  Future<void> setLanguage(String code) async =>
      (await SharedPreferences.getInstance()).setString(_kLanguage, code);

  Future<(double, double)?> getLocation() async {
    final p = await SharedPreferences.getInstance();
    final x = p.getDouble(_kLocX);
    final y = p.getDouble(_kLocY);
    if (x == null || y == null) return null;
    return (x, y);
  }

  Future<void> setLocation(double x, double y) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kLocX, x);
    await p.setDouble(_kLocY, y);
  }

  Future<List<AlertItem>> getAlerts() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_kAlerts) ?? [];
    return raw
        .map((s) => AlertItem.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.time.compareTo(a.time));
  }

  Future<void> addAlert(AlertItem item) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getStringList(_kAlerts) ?? [];
    raw.insert(0, jsonEncode(item.toJson()));
    if (raw.length > _maxAlerts) raw.removeRange(_maxAlerts, raw.length);
    await p.setStringList(_kAlerts, raw);
  }
}
