import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../providers/admin_providers.dart';

class AuditDashboardScreen extends ConsumerStatefulWidget {
  const AuditDashboardScreen({super.key});

  @override
  ConsumerState<AuditDashboardScreen> createState() => _AuditDashboardScreenState();
}

class _AuditDashboardScreenState extends ConsumerState<AuditDashboardScreen> {
  String _searchQuery = '';
  String _actionFilter = 'All';
  String _entityFilter = 'All';

  final List<String> _actions = ['All', 'CREATE', 'UPDATE', 'DELETE'];
  final List<String> _entities = [
    'All',
    'events',
    'registrations',
    'attendance',
    'results',
    'member_assignments',
    'event_points',
    'event_schedules',
    'yearly_archives',
    'yearly_imports',
    'profiles',
    'sarvottam_points',
    'app_settings',
  ];

  @override
  Widget build(BuildContext context) {
    final auditLogsAsync = ref.watch(auditLogsProvider);
    final p = context.palette;

    return Scaffold(
      appBar: LitLifeAppBar(
        title: 'Governance Audit Logs',
        showBack: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleIconButton(
              icon: Icons.refresh_rounded,
              size: 38,
              tooltip: 'Refresh',
              onTap: () => ref.invalidate(auditLogsProvider),
            ),
          ),
        ],
      ),
      backgroundColor: p.canvas,
      body: Column(
        children: [
          // Filter section
          _buildFilters(),

          // List of Audit logs
          Expanded(
            child: auditLogsAsync.when(
              data: (logs) {
                final filtered = logs.where((log) {
                  // Email match
                  final emailMatches = log.userEmail?.toLowerCase().contains(_searchQuery) ?? true;
                  final actionMatches = _actionFilter == 'All' || log.action.toUpperCase() == _actionFilter;
                  final entityMatches = _entityFilter == 'All' || log.entityType.toLowerCase() == _entityFilter;
                  return emailMatches && actionMatches && entityMatches;
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyView(
                    icon: Icons.history_rounded,
                    title: 'No audit records found',
                    subtitle: 'Try adjusting the search query or category filters.',
                  );
                }

                return RefreshIndicator(
                  color: p.accentDark,
                  onRefresh: () async {
                    ref.invalidate(auditLogsProvider);
                    await ref.read(auditLogsProvider.future);
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final log = filtered[index];
                      return _buildAuditCard(log);
                    },
                  ),
                );
              },
              loading: () => const LoadingView(message: 'Loading secure logs...'),
              error: (e, _) => ErrorView(
                message: 'Failed to retrieve logs: $e',
                onRetry: () => ref.invalidate(auditLogsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(bottom: BorderSide(color: p.borderSoft)),
      ),
      child: Column(
        children: [
          // Search input
          TextField(
            style: TextStyle(color: p.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search by operator email...',
              hintStyle: TextStyle(color: p.textMuted),
              prefixIcon: Icon(Icons.search, color: p.textSecondary),
              filled: true,
              fillColor: p.subtle,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: p.borderSoft),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: p.borderSoft),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onChanged: (val) {
              setState(() {
                _searchQuery = val.toLowerCase();
              });
            },
          ),
          const SizedBox(height: 12),

          // Dropdown filters row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderSoft),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _actionFilter,
                      dropdownColor: p.card,
                      style: TextStyle(color: p.textPrimary),
                      isExpanded: true,
                      onChanged: (val) {
                        if (val != null) setState(() => _actionFilter = val);
                      },
                      items: _actions.map((act) {
                        return DropdownMenuItem(value: act, child: Text(act));
                      }).toList(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: p.subtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.borderSoft),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _entityFilter,
                      dropdownColor: p.card,
                      style: TextStyle(color: p.textPrimary, fontSize: 13),
                      isExpanded: true,
                      onChanged: (val) {
                        if (val != null) setState(() => _entityFilter = val);
                      },
                      items: _entities.map((ent) {
                        return DropdownMenuItem(
                          value: ent,
                          child: Text(
                            ent == 'All' ? 'All Tables' : ent,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAuditCard(AuditExtended log) {
    final p = context.palette;
    final dateStr = DateFormat('MMM d, h:mm:ss a').format(log.createdAt);

    IconData actionIcon;
    Color iconColor;
    switch (log.action.toUpperCase()) {
      case 'CREATE':
        actionIcon = Icons.add_circle_outline_rounded;
        iconColor = p.greenFg;
        break;
      case 'UPDATE':
        actionIcon = Icons.edit_note_rounded;
        iconColor = p.iosBlue;
        break;
      case 'DELETE':
        actionIcon = Icons.remove_circle_outline_rounded;
        iconColor = p.redFg;
        break;
      default:
        actionIcon = Icons.history_rounded;
        iconColor = p.textSecondary;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.borderSoft,
          width: 1,
        ),
        boxShadow: p.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showAuditDetails(log),
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(actionIcon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${log.action} ${log.entityType.toUpperCase()}',
                              style: GoogleFonts.inter(
                                color: p.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            dateStr,
                            style: GoogleFonts.inter(
                              color: p.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Operator: ${log.userEmail ?? "System Trigger"}',
                        style: GoogleFonts.inter(
                          color: p.iosBlue,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Entity ID: ${log.entityId ?? "N/A"}',
                        style: GoogleFonts.inter(
                          color: p.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAuditDetails(AuditExtended log) {
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: p.borderSoft),
          ),
          title: Text(
            'Audit Log Metadata',
            style: GoogleFonts.inter(
              color: p.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.85,
            child: ListView(
              shrinkWrap: true,
              children: [
                _buildMetadataRow('Operation', log.action),
                _buildMetadataRow('Entity Type', log.entityType),
                _buildMetadataRow('Timestamp', DateFormat('yyyy-MM-dd HH:mm:ss').format(log.createdAt)),
                _buildMetadataRow('Operator Email', log.userEmail ?? 'System / Anonymous'),
                if (log.ipAddress != null) _buildMetadataRow('IP Address', log.ipAddress!),
                if (log.deviceInfo != null) _buildMetadataRow('Device Info', log.deviceInfo!),
                const SizedBox(height: 16),
                
                // Diff Values (Old red chip / New green chip matching prototype)
                if (log.previousValue != null) ...[
                  Divider(color: p.borderSoft),
                  const SizedBox(height: 8),
                  StatusChip(label: 'OLD STATE', color: p.redFg),
                  const SizedBox(height: 6),
                  _buildJsonBlock(log.previousValue!, bg: p.redBg, fg: p.redFg),
                ],
                if (log.newValue != null) ...[
                  Divider(color: p.borderSoft),
                  const SizedBox(height: 8),
                  StatusChip(label: 'NEW STATE', color: p.greenFg),
                  const SizedBox(height: 6),
                  _buildJsonBlock(log.newValue!, bg: p.greenBg, fg: p.greenFg),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Close', style: TextStyle(color: p.textSecondary)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetadataRow(String key, String val) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$key:',
              style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              val,
              style: TextStyle(color: p.textPrimary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJsonBlock(Map<String, dynamic> data, {Color? bg, Color? fg}) {
    final p = context.palette;
    const encoder = JsonEncoder.withIndent('  ');
    final formatted = encoder.convert(data);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg ?? p.subtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: (fg ?? p.borderSoft).withValues(alpha: 0.2)),
      ),
      child: Text(
        formatted,
        style: GoogleFonts.inter(
          color: fg ?? p.textPrimary,
          fontSize: 10.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
