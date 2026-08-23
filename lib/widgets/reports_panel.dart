import 'package:flutter/material.dart';

import '../models/incident_report.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ReportsPanel extends StatefulWidget {
  final List<IncidentReport> reports;
  final String? selectedReportId;
  final ValueChanged<IncidentReport>? onReportSelected;
  final ValueChanged<IncidentReport>? onStatusChanged;

  const ReportsPanel({
    super.key,
    required this.reports,
    this.selectedReportId,
    this.onReportSelected,
    this.onStatusChanged,
  });

  @override
  State<ReportsPanel> createState() => _ReportsPanelState();
}

class _ReportsPanelState extends State<ReportsPanel> {
  final _api = ApiService();
  String _filterStatus = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<IncidentReport> get _filteredReports {
    return widget.reports.where((r) {
      if (_filterStatus != 'all' &&
          r.status.toLowerCase() != _filterStatus.toLowerCase()) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchCategory = r.categoryLabel.toLowerCase().contains(q);
        final matchDesc = r.description.toLowerCase().contains(q);
        return matchCategory || matchDesc;
      }
      return true;
    }).toList();
  }

  Future<void> _updateStatus(IncidentReport report, String newStatus) async {
    try {
      final updated = await _api.updateIncidentStatus(report.id, newStatus);
      if (updated != null && mounted) {
        setState(() {
          report.status = newStatus;
        });
        widget.onStatusChanged?.call(report);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update status: $e')));
      }
    }
  }

  void _showImageDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 800, maxHeight: 600),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CS.border),
                color: CS.bgCard,
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                loadingBuilder: (ctx, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const SizedBox(
                    height: 300,
                    child: Center(
                      child: CircularProgressIndicator(color: CS.accent),
                    ),
                  );
                },
                errorBuilder: (ctx, error, stackTrace) => const SizedBox(
                  height: 200,
                  child: Center(
                    child: Text(
                      'Failed to load image',
                      style: TextStyle(color: CS.textMuted),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredReports;
    final newCount = widget.reports.where((r) => r.status == 'new').length;

    return Container(
      color: CS.bgCard.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: CS.riskHigh.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: CS.riskHigh.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.campaign_rounded,
                        color: CS.riskHigh,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Citizen Reports',
                            style: TextStyle(
                              color: CS.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Live incident alerts submitted via mobile app',
                            style: TextStyle(color: CS.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (newCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: CS.riskHigh,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$newCount NEW',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  style: const TextStyle(color: CS.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search reports by category or description...',
                    hintStyle: const TextStyle(
                      color: CS.textMuted,
                      fontSize: 13,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: CS.textMuted,
                      size: 18,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear_rounded,
                              color: CS.textMuted,
                              size: 16,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: CS.bgSurface.withValues(alpha: 0.6),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: CS.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: CS.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: CS.accent),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterTab(
                        label: 'All (${widget.reports.length})',
                        isSelected: _filterStatus == 'all',
                        onTap: () => setState(() => _filterStatus = 'all'),
                      ),
                      const SizedBox(width: 6),
                      _FilterTab(
                        label: 'New ($newCount)',
                        isSelected: _filterStatus == 'new',
                        badgeColor: CS.riskHigh,
                        onTap: () => setState(() => _filterStatus = 'new'),
                      ),
                      const SizedBox(width: 6),
                      _FilterTab(
                        label:
                            'Investigating (${widget.reports.where((r) => r.status == 'investigating').length})',
                        isSelected: _filterStatus == 'investigating',
                        badgeColor: const Color(0xFF3B82F6),
                        onTap: () =>
                            setState(() => _filterStatus = 'investigating'),
                      ),
                      const SizedBox(width: 6),
                      _FilterTab(
                        label:
                            'Resolved (${widget.reports.where((r) => r.status == 'resolved').length})',
                        isSelected: _filterStatus == 'resolved',
                        badgeColor: CS.riskLow,
                        onTap: () => setState(() => _filterStatus = 'resolved'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_rounded,
                          size: 48,
                          color: CS.textMuted.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.reports.isEmpty
                              ? 'No citizen reports submitted yet'
                              : 'No reports match filter',
                          style: const TextStyle(
                            color: CS.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final report = filtered[index];
                      final isSelected = report.id == widget.selectedReportId;
                      return _ReportCard(
                        report: report,
                        isSelected: isSelected,
                        onTap: () => widget.onReportSelected?.call(report),
                        onImageTap: (url) => _showImageDialog(context, url),
                        onStatusChange: (status) =>
                            _updateStatus(report, status),
                        timeText: _formatTime(report.createdAt),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _FilterTab({
    required this.label,
    required this.isSelected,
    this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (badgeColor ?? CS.accent).withValues(alpha: 0.18)
              : CS.bgSurface.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? (badgeColor ?? CS.accent)
                : CS.border.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? (badgeColor ?? CS.accent) : CS.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final IncidentReport report;
  final bool isSelected;
  final VoidCallback onTap;
  final ValueChanged<String> onImageTap;
  final ValueChanged<String> onStatusChange;
  final String timeText;

  const _ReportCard({
    required this.report,
    required this.isSelected,
    required this.onTap,
    required this.onImageTap,
    required this.onStatusChange,
    required this.timeText,
  });

  @override
  Widget build(BuildContext context) {
    final catColor = report.categoryColor;
    final statusColor = report.statusColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? catColor.withValues(alpha: 0.08)
              : CS.bgSurface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? catColor : CS.border.withValues(alpha: 0.6),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: catColor.withValues(alpha: 0.15),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: catColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(report.categoryIcon, color: catColor, size: 14),
                      const SizedBox(width: 5),
                      Text(
                        report.categoryLabel,
                        style: TextStyle(
                          color: catColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),

                PopupMenuButton<String>(
                  onSelected: onStatusChange,
                  tooltip: 'Change Status',
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: CS.border),
                  ),
                  color: CS.bgCard,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, color: statusColor, size: 6),
                        const SizedBox(width: 5),
                        Text(
                          report.statusLabel.toUpperCase(),
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          color: statusColor,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'new',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: CS.riskHigh, size: 8),
                          SizedBox(width: 8),
                          Text(
                            'Mark New',
                            style: TextStyle(
                              color: CS.textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'investigating',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: Color(0xFF3B82F6), size: 8),
                          SizedBox(width: 8),
                          Text(
                            'Mark Investigating',
                            style: TextStyle(
                              color: CS.textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'resolved',
                      child: Row(
                        children: [
                          Icon(Icons.circle, color: CS.riskLow, size: 8),
                          SizedBox(width: 8),
                          Text(
                            'Mark Resolved',
                            style: TextStyle(
                              color: CS.textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (report.description.isNotEmpty)
              Text(
                report.description,
                style: const TextStyle(
                  color: CS.textPrimary,
                  fontSize: 13,
                  height: 1.4,
                ),
              )
            else
              const Text(
                'No description provided',
                style: TextStyle(
                  color: CS.textMuted,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            const SizedBox(height: 10),

            if (report.fullPhotoUrl != null) ...[
              InkWell(
                onTap: () => onImageTap(report.fullPhotoUrl!),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CS.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.network(
                          report.fullPhotoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, error, stackTrace) => Container(
                            color: CS.bgSurface,
                            child: const Center(
                              child: Text(
                                'Photo unavailable',
                                style: TextStyle(
                                  color: CS.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.zoom_in_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Tap to expand',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            Row(
              children: [
                Icon(Icons.location_on_rounded, size: 13, color: CS.textMuted),
                const SizedBox(width: 4),
                Text(
                  'Map (${(report.x * 100).toStringAsFixed(0)}%, ${(report.y * 100).toStringAsFixed(0)}%)',
                  style: const TextStyle(color: CS.textMuted, fontSize: 11),
                ),
                const Spacer(),
                Icon(Icons.access_time_rounded, size: 12, color: CS.textMuted),
                const SizedBox(width: 4),
                Text(
                  timeText,
                  style: const TextStyle(color: CS.textMuted, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
