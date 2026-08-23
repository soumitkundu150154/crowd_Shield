/// Mirrors the `risk` object the backend emits everywhere:
/// {"score": 42.0, "level": "MEDIUM", "rate_of_change": 0.1}
class RiskInfo {
  final double score;
  final String level; // LOW | MEDIUM | HIGH
  const RiskInfo({required this.score, required this.level});

  factory RiskInfo.fromJson(dynamic j) {
    if (j == null) return const RiskInfo(score: 0, level: 'LOW');
    if (j is Map<String, dynamic>) {
      final score = (j['score'] as num?)?.toDouble() ?? (j['risk_score'] as num?)?.toDouble() ?? 0.0;
      final level = (j['level'] as String?) ?? (j['risk_level'] as String?) ?? 'LOW';
      return RiskInfo(score: score, level: level.toUpperCase());
    }
    if (j is String) {
      return RiskInfo(score: 0, level: j.toUpperCase());
    }
    return const RiskInfo(score: 0, level: 'LOW');
  }
}

/// A single camera/zone as returned by GET /public/venue.
class Zone {
  final String id;
  final String name;
  final double x; // normalized 0-1 on the venue map image
  final double y;
  final RiskInfo risk;

  const Zone({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.risk,
  });

  factory Zone.fromJson(Map<String, dynamic> j) => Zone(
        id: (j['id'] ?? j['camera_id'] ?? '').toString(),
        name: (j['name'] ?? j['camera_name'] ?? '').toString(),
        x: (j['x'] as num?)?.toDouble() ?? 0,
        y: (j['y'] as num?)?.toDouble() ?? 0,
        risk: j['risk'] != null
            ? RiskInfo.fromJson(j['risk'])
            : RiskInfo(
                score: (j['risk_score'] as num?)?.toDouble() ?? 0,
                level: (j['risk_level'] as String?) ?? 'LOW',
              ),
      );

  Zone copyWith({RiskInfo? risk}) => Zone(
        id: id,
        name: name,
        x: x,
        y: y,
        risk: risk ?? this.risk,
      );
}

/// Snapshot returned by GET /public/venue.
class VenueSnapshot {
  final bool exists;
  final String? venueId;
  final String? venueName;
  final String? mapImageUrl;
  final List<Zone> zones;

  const VenueSnapshot({
    required this.exists,
    this.venueId,
    this.venueName,
    this.mapImageUrl,
    this.zones = const [],
  });

  factory VenueSnapshot.fromJson(Map<String, dynamic> j) {
    if (j['exists'] != true) return const VenueSnapshot(exists: false);
    return VenueSnapshot(
      exists: true,
      venueId: j['venue_id'] as String?,
      venueName: j['venue_name'] as String?,
      mapImageUrl: j['map_image_url'] as String?,
      zones: ((j['zones'] as List?) ?? [])
          .map((z) => Zone.fromJson(z as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// One `zone_update` message from /ws/public. Only sent when a zone's risk
/// level actually changes. `announcement` mirrors announcement_service.py's
/// exact shape: {"summary": str, "announcements": {"English": str, "Hindi":
/// str, "Bengali": str}} (only those 3 languages are ever generated —
/// see ANNOUNCEMENT_LANGUAGES in announcement_service.py).
class ZoneUpdate {
  final String cameraId;
  final String cameraName;
  final double x;
  final double y;
  final RiskInfo risk;
  final Map<String, String> announcementsByLanguage;

  const ZoneUpdate({
    required this.cameraId,
    required this.cameraName,
    required this.x,
    required this.y,
    required this.risk,
    this.announcementsByLanguage = const {},
  });

  factory ZoneUpdate.fromJson(Map<String, dynamic> j) {
    final ann = j['announcement'];
    Map<String, String> byLang = {};
    if (ann is Map) {
      final subAnn = ann['announcements'];
      if (subAnn is Map) {
        subAnn.forEach((k, v) {
          if (v != null) byLang[k.toString()] = v.toString();
        });
      }
      ann.forEach((k, v) {
        if (v is String) byLang[k.toString()] = v;
      });
    }
    if (j['announcements'] is Map) {
      (j['announcements'] as Map).forEach((k, v) {
        if (v != null) byLang[k.toString()] = v.toString();
      });
    }

    final cameraId = (j['camera_id'] ?? j['id'] ?? j['zone_id'] ?? '').toString();
    final cameraName = (j['camera_name'] ?? j['name'] ?? j['zone_name'] ?? cameraId).toString();

    RiskInfo risk;
    if (j['risk'] != null) {
      risk = RiskInfo.fromJson(j['risk']);
    } else {
      risk = RiskInfo(
        score: (j['risk_score'] as num?)?.toDouble() ?? (j['score'] as num?)?.toDouble() ?? 0,
        level: (j['risk_level'] as String?) ?? (j['level'] as String?) ?? 'LOW',
      );
    }

    return ZoneUpdate(
      cameraId: cameraId,
      cameraName: cameraName,
      x: (j['x'] as num?)?.toDouble() ?? 0,
      y: (j['y'] as num?)?.toDouble() ?? 0,
      risk: risk,
      announcementsByLanguage: byLang,
    );
  }

  /// Picks the announcement text for the citizen's chosen app language
  /// (en/hi/bn/ta/es), falling back to English since the backend only
  /// ever generates English/Hindi/Bengali.
  String? textFor(String appLanguageCode) {
    if (announcementsByLanguage.isEmpty) return null;
    const map = {'en': 'English', 'hi': 'Hindi', 'bn': 'Bengali'};
    final backendLang = map[appLanguageCode];
    return announcementsByLanguage[backendLang] ??
        announcementsByLanguage['English'] ??
        announcementsByLanguage.values.first;
  }
}

/// A row in the local Alerts feed. Built client-side from ZoneUpdate
/// messages (the backend has no /alerts history endpoint — see README),
/// then persisted locally so the feed survives an app restart.
class AlertItem {
  final String id;
  final String zoneName;
  final String riskLevel;
  final String? message;
  final DateTime time;

  const AlertItem({
    required this.id,
    required this.zoneName,
    required this.riskLevel,
    required this.time,
    this.message,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'zoneName': zoneName,
        'riskLevel': riskLevel,
        'message': message,
        'time': time.toIso8601String(),
      };

  factory AlertItem.fromJson(Map<String, dynamic> j) => AlertItem(
        id: j['id'] as String,
        zoneName: j['zoneName'] as String,
        riskLevel: j['riskLevel'] as String,
        message: j['message'] as String?,
        time: DateTime.parse(j['time'] as String),
      );
}

const List<String> incidentCategories = [
  'stampede_risk',
  'medical',
  'lost_person',
  'other',
];
