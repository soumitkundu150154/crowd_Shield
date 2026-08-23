import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../models/models.dart';

class ApiService {
  Uri _u(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  /// GET /public/venue — map + each zone's current risk level.
  Future<VenueSnapshot> fetchVenue() async {
    final res = await http.get(_u('/public/venue')).timeout(
          const Duration(seconds: 10),
        );
    if (res.statusCode != 200) {
      throw Exception('Failed to load venue (${res.statusCode})');
    }
    return VenueSnapshot.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// The venue map image, served at GET /venue/map/image.
  String get mapImageUrl => '${AppConfig.apiBaseUrl}/venue/map/image';

  /// POST /incidents (multipart) — category, description, normalized x/y,
  /// optional photo. Mirrors the exact form fields main.py expects.
  Future<void> reportIncident({
    required String category,
    required String description,
    required double x,
    required double y,
    File? photo,
  }) async {
    final req = http.MultipartRequest('POST', _u('/incidents'));
    req.fields['category'] = category;
    req.fields['description'] = description;
    req.fields['x'] = x.toString();
    req.fields['y'] = y.toString();
    if (photo != null) {
      req.files.add(await http.MultipartFile.fromPath('photo', photo.path));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 30));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) {
      throw Exception('Failed to submit report (${res.statusCode})');
    }
  }
}
