import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'camera_plot_screen.dart';

class VenueSetupScreen extends StatefulWidget {
  const VenueSetupScreen({super.key});

  @override
  State<VenueSetupScreen> createState() => _VenueSetupScreenState();
}

class _VenueSetupScreenState extends State<VenueSetupScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  final _nameController = TextEditingController(text: 'Venue 1');
  File? _mapFile;
  bool _uploading = false;
  String? _error;

  late final AnimationController _glowController;
  late final Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _glowAnim = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _glowController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickMap() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file != null && file.path != null) {
      setState(() => _mapFile = File(file.path!));
    }
  }

  Future<void> _continue() async {
    if (_mapFile == null) {
      setState(() => _error = 'Pick a venue map image first');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final venue = await _api.uploadVenueMap(
        venueName: _nameController.text.trim().isEmpty
            ? 'Venue 1'
            : _nameController.text.trim(),
        mapImage: _mapFile!,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => CameraPlotScreen(venue: venue)),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 500),
              margin: const EdgeInsets.all(32),
              padding: const EdgeInsets.all(36),
              decoration: glassCard(borderRadius: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: AnimatedBuilder(
                      animation: _glowAnim,
                      builder: (context, child) => Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: CS.accent.withValues(alpha: 0.08),
                          border: Border.all(
                            color: CS.accent.withValues(
                              alpha: 0.2 + _glowAnim.value * 0.2,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CS.accent.withValues(
                                alpha: _glowAnim.value * 0.2,
                              ),
                              blurRadius: 30,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: child,
                      ),
                      child: const Icon(
                        Icons.shield_rounded,
                        size: 40,
                        color: CS.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'CrowdShield',
                    style: TextStyle(
                      color: CS.textPrimary,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'SET UP YOUR VENUE',
                    style: TextStyle(
                      color: CS.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 3,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Upload a map of the venue before you can plot cameras and open the control room.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CS.textSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 32),

                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: CS.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Venue name',
                      prefixIcon: Icon(
                        Icons.business_rounded,
                        color: CS.textMuted,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  OutlinedButton.icon(
                    onPressed: _pickMap,
                    icon: Icon(
                      _mapFile == null
                          ? Icons.map_outlined
                          : Icons.check_circle_rounded,
                      color: _mapFile == null ? CS.accent : CS.riskLow,
                    ),
                    label: Text(
                      _mapFile == null
                          ? 'Choose venue map image'
                          : 'Map selected: ${_mapFile!.path.split(Platform.pathSeparator).last}',
                      style: TextStyle(
                        color: _mapFile == null ? CS.accent : CS.riskLow,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: _mapFile == null
                            ? CS.accent.withValues(alpha: 0.4)
                            : CS.riskLow.withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),

                  if (_mapFile != null) ...[
                    const SizedBox(height: 20),
                    Container(
                      decoration: glassCard(
                        borderRadius: 14,
                        borderColor: CS.accent.withValues(alpha: 0.3),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.file(
                        _mapFile!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],

                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: CS.riskHigh.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CS.riskHigh.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: CS.riskHigh,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: CS.riskHigh,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),

                  FilledButton(
                    onPressed: _uploading ? null : _continue,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                    ),
                    child: _uploading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: CS.bg,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('Continue to camera setup'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 18),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
