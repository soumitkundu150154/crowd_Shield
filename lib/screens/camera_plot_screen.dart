import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/venue_models.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'dashboard_screen.dart';
import 'venue_setup_screen.dart';

/// Step 2 of setup: the venue manager taps on the uploaded map to drop a
/// camera pin, names it, and attaches a crowd-footage video that stands in
/// for that camera's live feed until real camera ingestion exists. The
/// control room is only reachable once at least one camera is plotted.
class CameraPlotScreen extends StatefulWidget {
  final VenueConfig venue;
  const CameraPlotScreen({super.key, required this.venue});

  @override
  State<CameraPlotScreen> createState() => _CameraPlotScreenState();
}

class _CameraPlotScreenState extends State<CameraPlotScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiService();
  late List<CameraConfig> _cameras;
  bool _saving = false;

  late final AnimationController _pinDropController;
  late final Animation<double> _pinDropAnim;

  @override
  void initState() {
    super.initState();
    _cameras = List.of(widget.venue.cameras);

    _pinDropController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _pinDropAnim = CurvedAnimation(
      parent: _pinDropController,
      curve: Curves.elasticOut,
    );
  }

  @override
  void dispose() {
    _pinDropController.dispose();
    super.dispose();
  }

  Future<void> _handleTap(Offset localPos, Size imageSize) async {
    final x = (localPos.dx / imageSize.width).clamp(0.0, 1.0);
    final y = (localPos.dy / imageSize.height).clamp(0.0, 1.0);
    final result = await _showAddCameraDialog();
    if (result == null) return;
    setState(() => _saving = true);
    try {
      final camera = await _api.addCamera(
        name: result.$1,
        x: x,
        y: y,
        video: result.$2,
      );
      setState(() => _cameras.add(camera));
      _pinDropController.forward(from: 0);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add camera: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<(String, File)?> _showAddCameraDialog() async {
    final nameController = TextEditingController(
      text: 'Camera ${_cameras.length + 1}',
    );
    File? video;
    return showDialog<(String, File)?>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: CS.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.videocam_rounded,
                  color: CS.accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Text('Plot a camera here'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameController,
                style: const TextStyle(color: CS.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Camera name',
                  prefixIcon: Icon(
                    Icons.label_outline_rounded,
                    color: CS.textMuted,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: Icon(
                  video == null
                      ? Icons.videocam_outlined
                      : Icons.check_circle_rounded,
                  color: video == null ? CS.accent : CS.riskLow,
                ),
                label: Text(
                  video == null
                      ? 'Choose crowd footage (simulated feed)'
                      : 'Selected: ${video!.path.split(Platform.pathSeparator).last}',
                  style: TextStyle(
                    color: video == null ? CS.accent : CS.riskLow,
                    fontSize: 13,
                  ),
                ),
                onPressed: () async {
                  final file = await FilePicker.pickFile(type: FileType.video);
                  if (file != null && file.path != null) {
                    setDialogState(() => video = File(file.path!));
                  }
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: video == null
                        ? CS.accent.withValues(alpha: 0.3)
                        : CS.riskLow.withValues(alpha: 0.3),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: CS.bgSurface.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: CS.textMuted,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No live cameras yet — this video loops to simulate a continuous feed for this camera position.',
                        style: TextStyle(
                          fontSize: 11,
                          color: CS.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.add_rounded, size: 18),
              onPressed: (nameController.text.trim().isEmpty || video == null)
                  ? null
                  : () => Navigator.pop(context, (
                      nameController.text.trim(),
                      video!,
                    )),
              label: const Text('Add camera'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeCamera(CameraConfig camera) async {
    await _api.removeCamera(camera.id);
    setState(() => _cameras.removeWhere((c) => c.id == camera.id));
  }

  /// Resets the entire venue (deletes all cameras + venue map) after
  /// confirming with the user, then navigates back to the setup screen.
  Future<void> _resetVenue() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: CS.riskHigh.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.warning_amber_rounded,
                color: CS.riskHigh,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Reset Venue'),
          ],
        ),
        content: const Text(
          'This will delete the venue map and all plotted cameras. You will need to set up the venue from scratch.\n\nAre you sure?',
          style: TextStyle(color: CS.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            style: FilledButton.styleFrom(
              backgroundColor: CS.riskHigh,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            label: const Text('Reset Everything'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final cameraIds = _cameras.map((c) => c.id).toList();
      await _api.resetVenue(cameraIds);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const VenueSetupScreen()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Reset failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: BoxDecoration(
              color: CS.bgCard.withValues(alpha: 0.8),
              border: const Border(bottom: BorderSide(color: CS.border)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: CS.accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CS.accent.withValues(alpha: 0.3)),
                  ),
                  child: const Icon(
                    Icons.map_rounded,
                    color: CS.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.venue.venueName,
                      style: const TextStyle(
                        color: CS.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'PLOT CAMERAS',
                      style: TextStyle(
                        color: CS.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                const Spacer(),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CS.accent.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CS.accent.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_rounded,
                        color: CS.accent,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_cameras.length} camera(s)',
                        style: const TextStyle(
                          color: CS.accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                Tooltip(
                  message: 'Reset venue & start over',
                  child: InkWell(
                    onTap: _resetVenue,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: CS.riskHigh.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CS.riskHigh.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Icon(
                        Icons.restart_alt_rounded,
                        color: CS.riskHigh.withValues(alpha: 0.7),
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                FilledButton.icon(
                  icon: const Icon(Icons.dashboard_rounded, size: 18),
                  label: const Text('Open Control Room'),
                  onPressed: _cameras.isEmpty
                      ? null
                      : () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => DashboardScreen(
                              venue: VenueConfig(
                                venueId: widget.venue.venueId,
                                venueName: widget.venue.venueName,
                                mapImageUrl: widget.venue.mapImageUrl,
                                cameras: _cameras,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
          if (_saving) const LinearProgressIndicator(),

          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      decoration: glassCard(borderRadius: 20),
                      clipBehavior: Clip.antiAlias,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return GestureDetector(
                            onTapDown: (details) => _handleTap(
                              details.localPosition,
                              Size(constraints.maxWidth, constraints.maxHeight),
                            ),
                            child: Stack(
                              children: [
                                SizedBox(
                                  width: constraints.maxWidth,
                                  height: constraints.maxHeight,
                                  child: Image.network(
                                    _api.mapImageFullUrl(
                                      widget.venue.mapImageUrl,
                                    ),
                                    fit: BoxFit.fill,
                                    color: Colors.black.withValues(alpha: 0.1),
                                    colorBlendMode: BlendMode.darken,
                                  ),
                                ),

                                for (final cam in _cameras)
                                  Positioned(
                                    left: cam.x * constraints.maxWidth - 18,
                                    top: cam.y * constraints.maxHeight - 18,
                                    child: ScaleTransition(
                                      scale: cam == _cameras.last
                                          ? _pinDropAnim
                                          : const AlwaysStoppedAnimation(1.0),
                                      child: Tooltip(
                                        message: cam.name,
                                        child: GestureDetector(
                                          onLongPress: () => _removeCamera(cam),
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: CS.accent.withValues(
                                                alpha: 0.15,
                                              ),
                                              border: Border.all(
                                                color: CS.accent,
                                                width: 1.5,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: CS.accent.withValues(
                                                    alpha: 0.3,
                                                  ),
                                                  blurRadius: 12,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.videocam_rounded,
                                              color: CS.accent,
                                              size: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                if (_cameras.isEmpty)
                                  const Positioned.fill(
                                    child: Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.touch_app_rounded,
                                            size: 48,
                                            color: CS.textMuted,
                                          ),
                                          SizedBox(height: 12),
                                          Text(
                                            'Tap anywhere on the map to plot a camera',
                                            style: TextStyle(
                                              color: CS.textMuted,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                Container(width: 1, color: CS.border),
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: CS.bgSurface.withValues(alpha: 0.3),
                          border: const Border(
                            bottom: BorderSide(color: CS.border),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: CS.accent,
                                  size: 16,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Instructions',
                                  style: TextStyle(
                                    color: CS.accent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                  color: CS.textSecondary,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                                children: [
                                  TextSpan(text: '• Tap the map to '),
                                  TextSpan(
                                    text: 'plot a camera\n',
                                    style: TextStyle(
                                      color: CS.accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  TextSpan(text: '• Long-press a pin to '),
                                  TextSpan(
                                    text: 'remove it',
                                    style: TextStyle(
                                      color: CS.riskHigh,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      Expanded(
                        child: _cameras.isEmpty
                            ? const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.videocam_off_rounded,
                                      size: 36,
                                      color: CS.textMuted,
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      'No cameras yet',
                                      style: TextStyle(
                                        color: CS.textMuted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                itemCount: _cameras.length,
                                separatorBuilder: (_, _) => const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                ),
                                itemBuilder: (context, i) {
                                  final cam = _cameras[i];
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 4,
                                    ),
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: CS.accent.withValues(
                                          alpha: 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.videocam_rounded,
                                        color: CS.accent,
                                        size: 18,
                                      ),
                                    ),
                                    title: Text(
                                      cam.name,
                                      style: const TextStyle(
                                        color: CS.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '(${cam.x.toStringAsFixed(2)}, ${cam.y.toStringAsFixed(2)})',
                                      style: const TextStyle(
                                        color: CS.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    trailing: IconButton(
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color: CS.riskHigh.withValues(
                                          alpha: 0.6,
                                        ),
                                        size: 20,
                                      ),
                                      onPressed: () => _removeCamera(cam),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
