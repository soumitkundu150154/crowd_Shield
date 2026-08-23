import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class IncidentReport {
  final String id;
  final String category;
  final String description;
  final double x; // normalized 0-1 position on venue map
  final double y;
  final String? photoUrl;
  final DateTime createdAt;
  String status; // 'new', 'investigating', 'resolved'

  IncidentReport({
    required this.id,
    required this.category,
    required this.description,
    required this.x,
    required this.y,
    this.photoUrl,
    required this.createdAt,
    this.status = 'new',
  });

  factory IncidentReport.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    try {
      parsedDate = json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now();
    } catch (_) {
      parsedDate = DateTime.now();
    }

    return IncidentReport(
      id: json['id'] ?? '',
      category: json['category'] ?? 'other',
      description: json['description'] ?? '',
      x: (json['x'] as num?)?.toDouble() ?? 0.5,
      y: (json['y'] as num?)?.toDouble() ?? 0.5,
      photoUrl: json['photo_url'],
      createdAt: parsedDate,
      status: json['status'] ?? 'new',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'description': description,
        'x': x,
        'y': y,
        'photo_url': photoUrl,
        'created_at': createdAt.toIso8601String(),
        'status': status,
      };

  String? get fullPhotoUrl =>
      photoUrl != null ? '$kApiBaseUrl$photoUrl' : null;

  String get categoryLabel {
    switch (category.toLowerCase()) {
      case 'stampede_risk':
      case 'stampede':
        return 'Stampede Risk';
      case 'medical':
      case 'medical_emergency':
        return 'Medical Emergency';
      case 'lost_person':
      case 'missing_person':
        return 'Lost Person';
      case 'fire':
      case 'fire_hazard':
        return 'Fire Hazard';
      case 'suspicious':
      case 'suspicious_activity':
        return 'Suspicious Activity';
      case 'overcrowding':
        return 'Overcrowding';
      default:
        final words = category.replaceAll('_', ' ').split(' ');
        return words
            .map((w) => w.isNotEmpty
                ? '${w[0].toUpperCase()}${w.substring(1)}'
                : '')
            .join(' ');
    }
  }

  IconData get categoryIcon {
    switch (category.toLowerCase()) {
      case 'stampede_risk':
      case 'stampede':
        return Icons.warning_amber_rounded;
      case 'medical':
      case 'medical_emergency':
        return Icons.medical_services_rounded;
      case 'lost_person':
      case 'missing_person':
        return Icons.person_search_rounded;
      case 'fire':
      case 'fire_hazard':
        return Icons.local_fire_department_rounded;
      case 'suspicious':
      case 'suspicious_activity':
        return Icons.policy_rounded;
      case 'overcrowding':
        return Icons.groups_rounded;
      default:
        return Icons.campaign_rounded;
    }
  }

  Color get categoryColor {
    switch (category.toLowerCase()) {
      case 'stampede_risk':
      case 'stampede':
      case 'fire':
      case 'fire_hazard':
        return CS.riskHigh;
      case 'medical':
      case 'medical_emergency':
        return const Color(0xFFEF4444);
      case 'lost_person':
      case 'missing_person':
        return const Color(0xFFF59E0B);
      case 'overcrowding':
      case 'suspicious':
        return CS.riskMedium;
      default:
        return CS.accent;
    }
  }

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'resolved':
        return CS.riskLow;
      case 'investigating':
      case 'in_progress':
        return const Color(0xFF3B82F6); // Blue
      case 'new':
      default:
        return CS.riskHigh;
    }
  }

  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'resolved':
        return 'Resolved';
      case 'investigating':
      case 'in_progress':
        return 'Investigating';
      case 'new':
      default:
        return 'New';
    }
  }
}
