import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/incident_report.dart';
import 'api_service.dart';

class TrendPoint {
  final double count;
  final double riskScore;
  TrendPoint({required this.count, required this.riskScore});

  factory TrendPoint.fromJson(Map<String, dynamic> json) => TrendPoint(
        count: (json['count'] as num).toDouble(),
        riskScore: (json['risk_score'] as num).toDouble(),
      );
}

class Announcement {
  final String summary;
  final Map<String, String> byLanguage;
  Announcement({required this.summary, required this.byLanguage});

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        summary: json['summary'] as String,
        byLanguage: Map<String, String>.from(json['announcements'] as Map),
      );
}

class CameraUpdate {
  final String cameraId;
  final String cameraName;
  final double count;
  final String riskLevel;
  final double riskScore;
  final List<dynamic> bottlenecks;
  final List<dynamic> reverseFlowCells;
  final List<dynamic> recommendations;
  final List<TrendPoint> trend;
  final Announcement? announcement;
  final String imageB64;

  /// Pre-decoded image bytes — avoids re-decoding base64 on every widget build.
  late final Uint8List imageBytes;

  CameraUpdate.fromJson(Map<String, dynamic> json)
      : cameraId = json['camera_id'],
        cameraName = json['camera_name'],
        count = (json['count'] as num).toDouble(),
        riskLevel = json['risk']['level'],
        riskScore = (json['risk']['score'] as num).toDouble(),
        bottlenecks = json['bottlenecks'],
        reverseFlowCells = json['reverse_flow_cells'],
        recommendations = json['recommendations'],
        trend = ((json['trend'] as List?) ?? [])
            .map((p) => TrendPoint.fromJson(p as Map<String, dynamic>))
            .toList(),
        announcement = json['announcement'] != null
            ? Announcement.fromJson(json['announcement'] as Map<String, dynamic>)
            : null,
        imageB64 = json['image_b64'] {
    // Decode once at construction, not on every widget build.
    imageBytes = base64Decode(imageB64);
  }
}

/// Wraps the /ws/dashboard websocket and re-emits parsed camera_update
/// and incident_report messages as Dart streams the dashboard screen can listen to.
class DashboardSocket {
  WebSocketChannel? _channel;
  final _controller = StreamController<CameraUpdate>.broadcast();
  final _incidentController = StreamController<IncidentReport>.broadcast();
  final _incidentStatusController = StreamController<Map<String, dynamic>>.broadcast();

  Stream<CameraUpdate> get updates => _controller.stream;
  Stream<IncidentReport> get incidentReports => _incidentController.stream;
  Stream<Map<String, dynamic>> get incidentStatusUpdates => _incidentStatusController.stream;

  void connect() {
    final wsUrl = kApiBaseUrl.replaceFirst('http', 'ws');
    _channel = WebSocketChannel.connect(Uri.parse('$wsUrl/ws/dashboard'));
    _channel!.stream.listen(
      (message) {
        final json = jsonDecode(message);
        if (json['type'] == 'camera_update') {
          _controller.add(CameraUpdate.fromJson(json));
        } else if (json['type'] == 'incident_report') {
          _incidentController.add(IncidentReport.fromJson(json));
        } else if (json['type'] == 'incident_status_update') {
          _incidentStatusController.add(json);
        }
      },
      onError: (_) {},
      onDone: () {},
    );
  }

  void dispose() {
    _channel?.sink.close();
    _controller.close();
    _incidentController.close();
    _incidentStatusController.close();
  }
}

