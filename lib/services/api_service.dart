import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/incident_report.dart';
import '../models/venue_models.dart';

/// Change this if the FastAPI backend runs somewhere other than localhost.
const String kApiBaseUrl = 'http://localhost:8000';

class ApiService {
  /// Fetches citizen-submitted incident reports (newest first).
  Future<List<IncidentReport>> fetchIncidents() async {
    try {
      final res = await http.get(Uri.parse('$kApiBaseUrl/incidents'));
      if (res.statusCode != 200) return [];
      final body = jsonDecode(res.body);
      final list = body['incidents'] as List? ?? [];
      return list
          .map((item) => IncidentReport.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print('Error fetching incidents: $e');
      return [];
    }
  }

  /// Updates the status of an incident report ('new', 'investigating', 'resolved').
  Future<IncidentReport?> updateIncidentStatus(
      String incidentId, String status) async {
    final res = await http.patch(
      Uri.parse('$kApiBaseUrl/incidents/$incidentId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'status': status}),
    );
    if (res.statusCode != 200) return null;
    return IncidentReport.fromJson(jsonDecode(res.body));
  }

  Future<VenueConfig?> getVenue() async {
    final res = await http.get(Uri.parse('$kApiBaseUrl/venue'));
    if (res.statusCode != 200) return null;
    final body = jsonDecode(res.body);
    if (body['exists'] != true) return null;
    return VenueConfig.fromJson(body);
  }

  Future<VenueConfig> uploadVenueMap({
    required String venueName,
    required File mapImage,
  }) async {
    final req =
        http.MultipartRequest('POST', Uri.parse('$kApiBaseUrl/venue/map'))
          ..fields['name'] = venueName
          ..files.add(
            await http.MultipartFile.fromPath('map_image', mapImage.path),
          );
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('Failed to upload venue map: ${res.body}');
    }
    // The upload endpoint only returns venue_id + map_image_url, so reload
    // the full venue object for a consistent shape across the app.
    final venue = await getVenue();
    if (venue == null) {
      throw Exception('Venue map uploaded but venue could not be reloaded');
    }
    return venue;
  }

  Future<CameraConfig> addCamera({
    required String name,
    required double x,
    required double y,
    required File video,
  }) async {
    final req =
        http.MultipartRequest('POST', Uri.parse('$kApiBaseUrl/venue/cameras'))
          ..fields['name'] = name
          ..fields['x'] = x.toString()
          ..fields['y'] = y.toString()
          ..files.add(await http.MultipartFile.fromPath('video', video.path));
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('Failed to add camera: ${res.body}');
    }
    return CameraConfig.fromJson(jsonDecode(res.body));
  }

  Future<void> removeCamera(String cameraId) async {
    await http.delete(Uri.parse('$kApiBaseUrl/venue/cameras/$cameraId'));
  }

  Future<void> startAllCameras() async {
    await http.post(Uri.parse('$kApiBaseUrl/venue/cameras/start_all'));
  }

  /// Removes every camera from the venue, then deletes the venue itself.
  Future<void> resetVenue(List<String> cameraIds) async {
    // Remove each camera first
    for (final id in cameraIds) {
      await removeCamera(id);
    }
    // Delete the venue config
    await http.delete(Uri.parse('$kApiBaseUrl/venue'));
  }

  /// Sends a message and chat history to the Groq-powered AI Copilot.
  Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    List<Map<String, String>>? history,
  }) async {
    final res = await http.post(
      Uri.parse('$kApiBaseUrl/venue/chat'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'message': message, 'history': history ?? []}),
    );
    if (res.statusCode != 200) {
      throw Exception('AI Chat request failed: ${res.body}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Checks AI Copilot status and whether a Groq API key is present.
  Future<Map<String, dynamic>> getAiStatus() async {
    try {
      final res = await http.get(Uri.parse('$kApiBaseUrl/venue/ai/status'));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {'has_groq_key': false, 'model': 'openai/gpt-oss-20b'};
  }

  String mapImageFullUrl(String relativeUrl) => '$kApiBaseUrl$relativeUrl';
}
