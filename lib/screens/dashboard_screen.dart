import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/incident_report.dart';
import '../models/venue_models.dart';
import '../services/api_service.dart';
import '../services/dashboard_socket.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_copilot_panel.dart';
import '../widgets/reports_panel.dart';
import '../widgets/trend_chart.dart';
import 'camera_plot_screen.dart';
import 'venue_setup_screen.dart';

/// The venue manager only reaches this screen after uploading a map and
/// plotting at least one camera. Shows the venue map with live risk-colored
/// camera pins, plus a detail panel for whichever camera is selected.
class DashboardScreen extends StatefulWidget {
  final VenueConfig venue;
  const DashboardScreen({super.key, required this.venue});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  final _api = ApiService();
  final _socket = DashboardSocket();
  final Map<String, CameraUpdate> _latest = {};
  String? _selectedCameraId;
  String? _selectedIncidentId;
  int _detailTab = 0; // 0: Camera Feed, 1: Citizen Reports
  List<IncidentReport> _incidents = [];
  bool _showCopilot = false;

  StreamSubscription<IncidentReport>? _incidentSub;
  StreamSubscription<Map<String, dynamic>>? _incidentStatusSub;

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  late final AnimationController _radarController;

  // ── Throttle: buffer incoming WS updates, flush to UI at ~3fps ──
  final Map<String, CameraUpdate> _buffer = {};
  Timer? _uiTimer;
  static const _uiInterval = Duration(milliseconds: 333); // ~3fps

  @override
  void initState() {
    super.initState();
    _socket.connect();
    // Buffer updates silently — no setState per message.
    _socket.updates.listen((update) {
      _buffer[update.cameraId] = update;
    });

    // Listen to citizen incident reports
    _incidentSub = _socket.incidentReports.listen((report) {
      if (mounted) {
        setState(() {
          _incidents.removeWhere((r) => r.id == report.id);
          _incidents.insert(0, report);
        });
      }
    });

    // Listen to incident status updates
    _incidentStatusSub = _socket.incidentStatusUpdates.listen((data) {
      final id = data['id'];
      final status = data['status'];
      if (id != null && status != null && mounted) {
        setState(() {
          final idx = _incidents.indexWhere((r) => r.id == id);
          if (idx != -1) {
            _incidents[idx].status = status;
          }
        });
      }
    });

    // Load initial incidents from backend
    _loadIncidents();

    // Periodically flush the buffer into _latest and trigger a single rebuild.
    _uiTimer = Timer.periodic(_uiInterval, (_) {
      if (_buffer.isNotEmpty) {
        setState(() {
          _latest.addAll(_buffer);
          _buffer.clear();
        });
      }
    });
    _api.startAllCameras();

    // Pulsing animation for live badges & camera pins
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Radar sweep for empty state
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  Future<void> _loadIncidents() async {
    final fetched = await _api.fetchIncidents();
    if (mounted) {
      setState(() {
        _incidents = fetched;
      });
    }
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    _incidentSub?.cancel();
    _incidentStatusSub?.cancel();
    _socket.dispose();
    _pulseController.dispose();
    _radarController.dispose();
    super.dispose();
  }


  Color _riskColor(String? level) => CS.riskColor(level);

  /// Shows a confirmation dialog, then resets the venue (deletes all cameras
  /// and the venue map) and navigates back to the setup screen.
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
              child: const Icon(Icons.warning_amber_rounded, color: CS.riskHigh, size: 18),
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
      final cameraIds = widget.venue.cameras.map((c) => c.id).toList();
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

  /// Navigates back to camera plot screen to add/remove cameras.
  void _editCameras() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CameraPlotScreen(venue: widget.venue),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        _selectedCameraId != null ? _latest[_selectedCameraId] : null;
    final overallHigh =
        _latest.values.where((u) => u.riskLevel == 'HIGH').length;
    final totalCount = _latest.values.fold<double>(
      0,
      (sum, u) => sum + u.count,
    );

    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              // ── Custom header bar ──
              _buildHeader(overallHigh, totalCount),
              const Divider(height: 1),
              // ── Main content ──
              Expanded(
                child: Row(
                  children: [
                    // ── Map panel ──
                    Expanded(flex: 3, child: _buildMapPanel()),
                    // ── Vertical divider ──
                    Container(width: 1, color: CS.border),
                    // ── Detail sidebar ──
                    SizedBox(width: 400, child: _buildDetailPanel(selected)),
                  ],
                ),
              ),
            ],
          ),
          // ── Floating AI Copilot Panel ──
          if (_showCopilot)
            Positioned(
              top: 75,
              right: 20,
              bottom: 20,
              child: AiCopilotPanel(
                onClose: () => setState(() => _showCopilot = false),
              ),
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  HEADER
  // ─────────────────────────────────────────────
  Widget _buildHeader(int highRiskCount, double totalCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: CS.bgCard.withValues(alpha: 0.8),
        border: const Border(bottom: BorderSide(color: CS.border)),
      ),
      child: Row(
        children: [
          // Shield icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: CS.accent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: CS.accent.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.shield_rounded, color: CS.accent, size: 22),
          ),
          const SizedBox(width: 14),
          // Venue name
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
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Text('CONTROL ROOM',
                      style: TextStyle(
                          color: CS.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2)),
                  const SizedBox(width: 10),
                  // LIVE badge
                  AnimatedBuilder(
                    animation: _pulseAnim,
                    builder: (context, child) => Opacity(
                      opacity: _pulseAnim.value,
                      child: child,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: CS.riskHigh.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border:
                            Border.all(color: CS.riskHigh.withValues(alpha: 0.4)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, color: CS.riskHigh, size: 6),
                          SizedBox(width: 4),
                          Text('LIVE',
                              style: TextStyle(
                                  color: CS.riskHigh,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.5)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          // ── Stat cards ──
          _StatCard(
            icon: Icons.videocam_rounded,
            label: 'CAMERAS',
            value: '${widget.venue.cameras.length}',
            color: CS.accent,
          ),
          const SizedBox(width: 12),
          _StatCard(
            icon: Icons.groups_rounded,
            label: 'CROWD',
            value: totalCount.toStringAsFixed(0),
            color: CS.accent,
          ),
          const SizedBox(width: 12),
          _StatCard(
            icon: Icons.warning_amber_rounded,
            label: 'HIGH RISK',
            value: '$highRiskCount',
            color: highRiskCount > 0 ? CS.riskHigh : CS.riskLow,
            glow: highRiskCount > 0,
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => setState(() => _detailTab = 1),
            borderRadius: BorderRadius.circular(12),
            child: _StatCard(
              icon: Icons.campaign_rounded,
              label: 'REPORTS',
              value: '${_incidents.length}',
              color: _incidents.any((r) => r.status == 'new')
                  ? CS.riskHigh
                  : CS.accent,
              glow: _incidents.any((r) => r.status == 'new'),
            ),
          ),
          const SizedBox(width: 14),
          // ── AI Copilot Button ──
          InkWell(
            onTap: () => setState(() => _showCopilot = !_showCopilot),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _showCopilot
                      ? [CS.accent.withValues(alpha: 0.28), CS.accent.withValues(alpha: 0.12)]
                      : [CS.bgSurface.withValues(alpha: 0.8), CS.bgSurface.withValues(alpha: 0.4)],
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _showCopilot ? CS.accent : CS.accent.withValues(alpha: 0.35),
                ),
                boxShadow: _showCopilot
                    ? [
                        BoxShadow(
                          color: CS.accent.withValues(alpha: 0.25),
                          blurRadius: 12,
                          spreadRadius: 1,
                        )
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: _showCopilot ? CS.accent : CS.accent.withValues(alpha: 0.85),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'AI COPILOT',
                    style: TextStyle(
                      color: _showCopilot ? CS.accent : CS.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          // ── Settings menu ──
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: CS.bgSurface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: CS.border),
              ),
              child: const Icon(Icons.settings_rounded, color: CS.textSecondary, size: 20),
            ),
            color: CS.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: CS.border),
            ),
            onSelected: (value) {
              switch (value) {
                case 'edit_cameras':
                  _editCameras();
                case 'reset':
                  _resetVenue();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit_cameras',
                child: Row(
                  children: [
                    Icon(Icons.videocam_rounded, color: CS.accent.withValues(alpha: 0.7), size: 18),
                    const SizedBox(width: 10),
                    const Text('Edit Cameras', style: TextStyle(color: CS.textPrimary, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.delete_forever_rounded, color: CS.riskHigh.withValues(alpha: 0.7), size: 18),
                    const SizedBox(width: 10),
                    const Text('Reset Venue', style: TextStyle(color: CS.riskHigh, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  MAP PANEL
  // ─────────────────────────────────────────────
  Widget _buildMapPanel() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Container(
        decoration: glassCard(borderRadius: 20),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                // Map image
                SizedBox(
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  child: Image.network(
                    _api.mapImageFullUrl(widget.venue.mapImageUrl),
                    fit: BoxFit.fill,
                    color: Colors.black.withValues(alpha: 0.15),
                    colorBlendMode: BlendMode.darken,
                  ),
                ),
                // Dark overlay gradient at edges
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.2,
                        colors: [
                          Colors.transparent,
                          CS.bg.withValues(alpha: 0.3),
                        ],
                      ),
                    ),
                  ),
                ),
                // Camera pins
                for (final cam in widget.venue.cameras)
                  Positioned(
                    left: cam.x * constraints.maxWidth - 22,
                    top: cam.y * constraints.maxHeight - 22,
                    child: _CameraPin(
                      camera: cam,
                      update: _latest[cam.id],
                      isSelected: cam.id == _selectedCameraId,
                      pulseAnimation: _pulseAnim,
                      onTap: () =>
                          setState(() {
                            _selectedCameraId = cam.id;
                            _detailTab = 0;
                          }),
                    ),
                  ),
                // Citizen report pins
                for (final report in _incidents)
                  Positioned(
                    left: report.x * constraints.maxWidth - 19,
                    top: report.y * constraints.maxHeight - 19,
                    child: _ReportPin(
                      report: report,
                      isSelected:
                          report.id == _selectedIncidentId && _detailTab == 1,
                      pulseAnimation: _pulseAnim,
                      onTap: () {
                        setState(() {
                          _selectedIncidentId = report.id;
                          _detailTab = 1;
                        });
                      },
                    ),
                  ),
                // Map legend
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: glassCard(borderRadius: 10,
                        color: CS.bg.withValues(alpha: 0.8)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _LegendDot(color: CS.riskLow, label: 'Low'),
                        SizedBox(width: 12),
                        _LegendDot(color: CS.riskMedium, label: 'Med'),
                        SizedBox(width: 12),
                        _LegendDot(color: CS.riskHigh, label: 'High'),
                        SizedBox(width: 12),
                        _LegendDot(color: Color(0xFFEF4444), label: 'Report'),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  //  DETAIL PANEL
  // ─────────────────────────────────────────────
  Widget _buildDetailPanel(CameraUpdate? selected) {
    final newReportsCount = _incidents.where((r) => r.status == 'new').length;

    return Container(
      color: CS.bgCard.withValues(alpha: 0.4),
      child: Column(
        children: [
          // ── Detail sidebar tab bar ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: CS.border)),
              color: CS.bgCard,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TabButton(
                    icon: Icons.videocam_rounded,
                    label: 'Camera Feed',
                    isSelected: _detailTab == 0,
                    onTap: () => setState(() => _detailTab = 0),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TabButton(
                    icon: Icons.campaign_rounded,
                    label: 'Reports (${_incidents.length})',
                    badgeCount: newReportsCount,
                    isSelected: _detailTab == 1,
                    badgeColor: CS.riskHigh,
                    onTap: () => setState(() => _detailTab = 1),
                  ),
                ),
              ],
            ),
          ),

          // ── Content view ──
          Expanded(
            child: _detailTab == 1
                ? ReportsPanel(
                    reports: _incidents,
                    selectedReportId: _selectedIncidentId,
                    onReportSelected: (report) {
                      setState(() {
                        _selectedIncidentId = report.id;
                      });
                    },
                    onStatusChanged: (_) {
                      setState(() {});
                    },
                  )
                : (selected == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _radarController,
                              builder: (context, child) => Transform.rotate(
                                angle: _radarController.value * 2 * math.pi,
                                child: child,
                              ),
                              child: Icon(Icons.radar_rounded,
                                  size: 56,
                                  color: CS.accent.withValues(alpha: 0.3)),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              widget.venue.cameras.isEmpty
                                  ? 'No cameras plotted'
                                  : 'Select a camera pin to view its feed',
                              style: const TextStyle(
                                  color: CS.textMuted, fontSize: 14),
                            ),
                          ],
                        ),
                      )
                    : _buildCameraFeedDetail(selected)),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraFeedDetail(CameraUpdate selected) {
    final riskCol = _riskColor(selected.riskLevel);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Camera name + status ──
            Row(
              children: [
                Icon(Icons.videocam_rounded, color: riskCol, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    selected.cameraName,
                    style: const TextStyle(
                        color: CS.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: riskCol.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: riskCol.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CS.riskIcon(selected.riskLevel),
                          color: riskCol, size: 14),
                      const SizedBox(width: 5),
                      Text(
                        selected.riskLevel,
                        style: TextStyle(
                            color: riskCol,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Feed image ──
            Container(
              decoration: glowBorder(color: riskCol, radius: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    Image.memory(
                      selected.imageBytes,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                    // LIVE overlay badge
                    Positioned(
                      top: 10,
                      right: 10,
                      child: AnimatedBuilder(
                        animation: _pulseAnim,
                        builder: (context, child) => Opacity(
                          opacity: 0.5 + _pulseAnim.value * 0.5,
                          child: child,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: CS.riskHigh.withValues(alpha: 0.5)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, color: CS.riskHigh, size: 6),
                              SizedBox(width: 4),
                              Text('LIVE',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Stats row ──
            Row(
              children: [
                Expanded(
                  child: _DetailStat(
                    label: 'CROWD COUNT',
                    value: selected.count.toStringAsFixed(1),
                    icon: Icons.groups_rounded,
                    color: CS.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _DetailStat(
                    label: 'RISK SCORE',
                    value: selected.riskScore.toString(),
                    icon: CS.riskIcon(selected.riskLevel),
                    color: riskCol,
                  ),
                ),
              ],
            ),

            // ── Trend ──
            const SizedBox(height: 20),
            _SectionHeader(
                icon: Icons.show_chart_rounded,
                label: 'Trend (recent frames)',
                color: CS.accent),
            const SizedBox(height: 8),
            TrendChart(points: selected.trend),

            // ── Bottlenecks ──
            if (selected.bottlenecks.isNotEmpty) ...[
              const SizedBox(height: 20),
              _SectionHeader(
                  icon: Icons.warning_amber_rounded,
                  label: 'Bottlenecks',
                  color: CS.riskMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: selected.bottlenecks
                    .map((b) => _InfoChip(
                          icon: Icons.grid_view_rounded,
                          text:
                              'Cell (${b['row']}, ${b['col']})  ×${b['count']}',
                          color: CS.riskMedium,
                        ))
                    .toList(),
              ),
            ],

            // ── Reverse flow ──
            if (selected.reverseFlowCells.isNotEmpty) ...[
              const SizedBox(height: 20),
              _SectionHeader(
                  icon: Icons.swap_horiz_rounded,
                  label: 'Reverse Flow',
                  color: CS.riskHigh),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: selected.reverseFlowCells
                    .map((c) => _InfoChip(
                          icon: Icons.swap_horiz_rounded,
                          text: 'Cell (${c['row']}, ${c['col']})',
                          color: CS.riskHigh,
                        ))
                    .toList(),
              ),
            ],

            // ── Generated announcement ──
            if (selected.announcement != null) ...[
              const SizedBox(height: 20),
              _SectionHeader(
                  icon: Icons.campaign_rounded,
                  label: 'Generated Announcement',
                  color: CS.accent),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: CS.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CS.accent.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.announcement!.summary,
                      style: const TextStyle(
                          color: CS.textMuted,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    for (final entry in selected.announcement!.byLanguage.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(
                                color: CS.textSecondary, fontSize: 13, height: 1.4),
                            children: [
                              TextSpan(
                                text: '${entry.key}: ',
                                style: const TextStyle(
                                    color: CS.textPrimary, fontWeight: FontWeight.w700),
                              ),
                              TextSpan(text: entry.value),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            // ── Recommendations ──
            const SizedBox(height: 20),
            _SectionHeader(
                icon: Icons.lightbulb_outline_rounded,
                label: 'Recommended Actions',
                color: CS.accent),
            const SizedBox(height: 8),
            for (final action in selected.recommendations)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: CS.bgSurface.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border(
                      left: BorderSide(color: CS.accent.withValues(alpha: 0.6), width: 3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.arrow_forward_ios_rounded,
                          size: 12, color: CS.accent.withValues(alpha: 0.7)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(action.toString(),
                            style: const TextStyle(
                                color: CS.textSecondary, fontSize: 13, height: 1.4)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
  }
}

// ═══════════════════════════════════════════════════════
//  EXTRACTED WIDGETS (pure UI, no logic)
// ═══════════════════════════════════════════════════════

/// A single stat card shown in the header bar.
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool glow;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.glow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: glow
            ? [BoxShadow(color: color.withValues(alpha: 0.15), blurRadius: 20)]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label,
                  style: TextStyle(
                      color: color.withValues(alpha: 0.7),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5)),
              Text(value,
                  style: TextStyle(
                      color: color,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ],
      ),
    );
  }
}

/// An interactive camera pin on the map with pulsing risk-color ring.
class _CameraPin extends StatelessWidget {
  final CameraConfig camera;
  final CameraUpdate? update;
  final bool isSelected;
  final Animation<double> pulseAnimation;
  final VoidCallback onTap;

  const _CameraPin({
    required this.camera,
    required this.update,
    required this.isSelected,
    required this.pulseAnimation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = CS.riskColor(update?.riskLevel);
    final count = update?.count.toStringAsFixed(0) ?? '-';

    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: pulseAnimation,
        builder: (context, child) {
          final pulseScale =
              update?.riskLevel == 'HIGH' ? 1.0 + pulseAnimation.value * 0.15 : 1.0;
          return Transform.scale(
            scale: isSelected ? 1.2 : pulseScale,
            child: child,
          );
        },
        child: Tooltip(
          message: '${camera.name}  •  $count people',
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.2),
              border: Border.all(
                color: isSelected ? CS.accent : color,
                width: isSelected ? 2.5 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 16,
                    spreadRadius: 2),
                if (isSelected)
                  BoxShadow(
                      color: CS.accent.withValues(alpha: 0.3),
                      blurRadius: 20,
                      spreadRadius: 4),
              ],
            ),
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  boxShadow: [
                    BoxShadow(
                        color: color.withValues(alpha: 0.5), blurRadius: 8),
                  ],
                ),
                child: Center(
                  child: Text(
                    count,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A colored dot + label used in the map legend.
class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(color: CS.textSecondary, fontSize: 11)),
      ],
    );
  }
}

/// A stat box inside the detail panel.
class _DetailStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _DetailStat(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color.withValues(alpha: 0.6), size: 14),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      color: color.withValues(alpha: 0.6),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5)),
            ],
          ),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 26, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Section header with icon and label used in the detail panel.
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _SectionHeader(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5)),
      ],
    );
  }
}

/// A small chip used for bottleneck / reverse-flow cells.
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _InfoChip(
      {required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color.withValues(alpha: 0.6), size: 13),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// An interactive citizen report pin on the map.
class _ReportPin extends StatelessWidget {
  final IncidentReport report;
  final bool isSelected;
  final Animation<double> pulseAnimation;
  final VoidCallback onTap;

  const _ReportPin({
    required this.report,
    required this.isSelected,
    required this.pulseAnimation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = report.categoryColor;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: pulseAnimation,
        builder: (context, child) {
          final pulseScale =
              report.status == 'new' ? 1.0 + pulseAnimation.value * 0.15 : 1.0;
          return Transform.scale(
            scale: isSelected ? 1.25 : pulseScale,
            child: child,
          );
        },
        child: Tooltip(
          message: 'REPORT: ${report.categoryLabel}\n${report.description}',
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.25),
              border: Border.all(
                color: isSelected ? Colors.white : color,
                width: isSelected ? 2.5 : 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
                if (isSelected)
                  BoxShadow(
                    color: color.withValues(alpha: 0.6),
                    blurRadius: 18,
                    spreadRadius: 4,
                  ),
              ],
            ),
            child: Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                ),
                child: Icon(
                  report.categoryIcon,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tab selector button at the top of detail sidebar.
class _TabButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final int badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _TabButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    this.badgeCount = 0,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? CS.accent.withValues(alpha: 0.15)
              : CS.bgSurface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? CS.accent
                : CS.border.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 16,
                color: isSelected ? CS.accent : CS.textSecondary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? CS.textPrimary : CS.textSecondary,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor ?? CS.riskHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

