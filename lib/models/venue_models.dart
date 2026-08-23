class CameraConfig {
  final String id;
  final String name;
  final double x; // normalized 0-1 position on the venue map
  final double y;
  String status;

  CameraConfig({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    this.status = 'idle',
  });

  factory CameraConfig.fromJson(Map<String, dynamic> json) => CameraConfig(
        id: json['id'],
        name: json['name'],
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        status: json['status'] ?? 'idle',
      );
}

class VenueConfig {
  final String venueId;
  final String venueName;
  final String mapImageUrl;
  final List<CameraConfig> cameras;

  VenueConfig({
    required this.venueId,
    required this.venueName,
    required this.mapImageUrl,
    required this.cameras,
  });

  factory VenueConfig.fromJson(Map<String, dynamic> json) => VenueConfig(
        venueId: json['venue_id'],
        venueName: json['venue_name'] ?? 'Venue',
        mapImageUrl: json['map_image_url'],
        cameras: (json['cameras'] as List)
            .map((c) => CameraConfig.fromJson(c))
            .toList(),
      );
}
