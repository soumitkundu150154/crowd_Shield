import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'location_picker_screen.dart';

class ReportIncidentScreen extends StatefulWidget {
  const ReportIncidentScreen({super.key});

  @override
  State<ReportIncidentScreen> createState() => _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends State<ReportIncidentScreen> {
  String _category = incidentCategories.first;
  final _descriptionCtrl = TextEditingController();
  File? _photo;
  bool _submitting = false;

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    super.dispose();
  }

  String _categoryLabel(String c, AppStrings s) {
    switch (c) {
      case 'stampede_risk':
        return s.catStampede;
      case 'medical':
        return s.catMedical;
      case 'lost_person':
        return s.catLostPerson;
      default:
        return s.catOther;
    }
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 70);
    if (picked != null) setState(() => _photo = File(picked.path));
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');
    final loc = app.myLocation;
    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.setLocationFirst)));
      return;
    }
    setState(() => _submitting = true);
    try {
      await app.api.reportIncident(
        category: _category,
        description: _descriptionCtrl.text.trim(),
        x: loc.$1,
        y: loc.$2,
        photo: _photo,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.submitted)));
        setState(() {
          _descriptionCtrl.clear();
          _photo = null;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.submitFailed)));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = AppStrings.of(app.languageCode ?? 'en');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.category, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          ...incidentCategories.map((c) => RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: c,
                groupValue: _category,
                onChanged: (v) => setState(() => _category = v!),
                title: Text(_categoryLabel(c, s)),
              )),
          const SizedBox(height: 8),
          Text(s.description, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _descriptionCtrl,
            maxLines: 4,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickPhoto,
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text(s.addPhotoOptional),
          ),
          if (_photo != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(_photo!, height: 160, fit: BoxFit.cover),
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
            ),
            icon: const Icon(Icons.place_outlined),
            label: Text(app.myLocation == null ? s.tapToSetLocation : s.locationSet),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(s.submit),
          ),
        ],
      ),
    );
  }
}
