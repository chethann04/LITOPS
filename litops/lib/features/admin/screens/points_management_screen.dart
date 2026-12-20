import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/enums/enums.dart';
import '../../../core/models/models.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../providers/admin_providers.dart';
import '../../auth/providers/auth_provider.dart';

// Local provider for loading events
final adminEventsProvider = FutureProvider<List<Event>>((ref) async {
  final data = await SupabaseConfig.client
      .from(SupabaseTables.events)
      .select();
  final list = (data as List).map((e) => Event.fromJson(e)).toList();
  list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return list;
});

class PointsManagementScreen extends ConsumerStatefulWidget {
  const PointsManagementScreen({super.key});

  @override
  ConsumerState<PointsManagementScreen> createState() => _PointsManagementScreenState();
}

class _PointsManagementScreenState extends ConsumerState<PointsManagementScreen> {
  @override
  Widget build(BuildContext context) {
    final pointsAsync = ref.watch(eventPointsProvider);
    final p = context.palette;

    return Scaffold(
      appBar: LitLifeAppBar(
        title: 'Sarvottam Point Governance',
        showBack: true,
        actions: [
          CircleIconButton(
            icon: Icons.add_moderator_rounded,
            iconColor: p.greenFg,
            onTap: () => _showAllocatePointsSheet(context),
          ),
        ],
      ),
      backgroundColor: p.canvas,
      body: Column(
        children: [
          // Department Rankings Summary Card
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: _DepartmentRankingsPreview(),
          ),

          Padding(
            padding: const EdgeInsets.only(left: 20, right: 20, top: 16, bottom: 8),
            child: Row(
              children: [
                Text(
                  'Point Allocations History',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          // Points Allocations History List
          Expanded(
            child: pointsAsync.when(
              data: (points) {
                if (points.isEmpty) {
                  return const EmptyView(
                    icon: Icons.history_rounded,
                    title: 'No point allocations found',
                    subtitle: 'Use the top-right button to award points to departments.',
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: points.length,
                  itemBuilder: (context, index) {
                    final point = points[index];
                    return _buildPointRecordCard(point);
                  },
                );
              },
              loading: () => const LoadingView(message: 'Loading point records...'),
              error: (e, _) => ErrorView(
                message: 'Failed to load point records: $e',
                onRetry: () => ref.invalidate(eventPointsProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPointRecordCard(EventPoint record) {
    final dateStr = DateFormat('MMM d, yyyy • h:mm a').format(record.createdAt);
    final p = context.palette;

    return ClayCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16.0),
      borderRadius: 20,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: p.amberBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  '+${record.points}',
                  style: GoogleFonts.inter(
                    color: p.amberFg,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'PTS',
                  style: GoogleFonts.inter(
                    color: p.amberFg.withValues(alpha: 0.8),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Branch: ${record.branch}',
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  record.reason,
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 12,
                  ),
                ),
                if (record.position != null) ...[
                  const SizedBox(height: 6),
                  StatusChip(
                    label: record.position!.label,
                    color: p.greenFg,
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  dateStr,
                  style: GoogleFonts.inter(
                    color: p.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: p.redFg),
            onPressed: () => _confirmDeletePoints(record),
          ),
        ],
      ),
    );
  }

  void _confirmDeletePoints(EventPoint record) {
    ConfirmDialog.show(
      context,
      title: 'Revoke Point Allocation',
      message: 'Are you sure you want to revoke ${record.points} points awarded to ${record.branch}?',
      confirmText: 'Revoke',
      confirmColor: Colors.redAccent,
      onConfirm: () async {
        try {
          await ref.read(adminControllerProvider).deleteEventPoints(record.id);
          AppToast.success(context, 'Point allocation revoked successfully');
        } catch (e) {
          AppToast.error(context, 'Failed to revoke points: $e');
        }
      },
    );
  }

  void _showAllocatePointsSheet(BuildContext context) {
    final p = context.palette;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.6,
          expand: false,
          builder: (context, scrollController) {
            return _AllocatePointsSheet(scrollController: scrollController);
          },
        );
      },
    );
  }
}

// Sub-widget for Rankings Preview
class _DepartmentRankingsPreview extends ConsumerWidget {
  const _DepartmentRankingsPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rankingsAsync = ref.watch(departmentRankingsProvider);
    final p = context.palette;

    return ClayCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Department Rankings (Live)',
                style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Icon(Icons.leaderboard_rounded, color: p.amberFg, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          rankingsAsync.when(
            data: (rankings) {
              if (rankings.isEmpty) {
                return Text(
                  'No point data recorded for the current fest.',
                  style: GoogleFonts.inter(color: p.textMuted, fontSize: 13),
                );
              }

              // Take top 3
              final topRankings = rankings.take(3).toList();
              return Column(
                children: List.generate(topRankings.length, (index) {
                  final rank = topRankings[index];
                  final medalColors = [
                    p.amberFg, // Gold
                    p.textSecondary, // Silver
                    const Color(0xFFB45309), // Bronze
                  ];
                  final color = index < medalColors.length ? medalColors[index] : p.textMuted;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: color.withValues(alpha: 0.15),
                              child: Text(
                                '${index + 1}',
                                style: GoogleFonts.inter(color: color, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              rank.branch,
                              style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Text(
                          '${rank.totalPoints} pts',
                          style: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              );
            },
            loading: () => const Center(
              child: SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (e, _) => const SizedBox(),
          ),
        ],
      ),
    );
  }
}

// Points allocation form sheet
class _AllocatePointsSheet extends ConsumerStatefulWidget {
  final ScrollController scrollController;
  const _AllocatePointsSheet({required this.scrollController});

  @override
  ConsumerState<_AllocatePointsSheet> createState() => _AllocatePointsSheetState();
}

class _AllocatePointsSheetState extends ConsumerState<_AllocatePointsSheet> {
  final _formKey = GlobalKey<FormState>();
  
  // Input fields
  Event? _selectedEvent;
  String? _selectedBranch;
  ResultPosition? _selectedPosition;
  final _pointsCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  
  bool _isSaving = false;

  final List<String> _branches = [
    'CSE', 'ISE', 'CI', 'CB', 'RI', 'ECE', 'VL', 'EI', 'EE', 'CV', 'ME'
  ];

  @override
  void dispose() {
    _pointsCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  // Set default points based on result position selection
  void _onPositionChanged(ResultPosition? pos) {
    setState(() {
      _selectedPosition = pos;
      if (pos != null) {
        _pointsCtrl.text = pos.points.toString();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(adminEventsProvider);
    final p = context.palette;

    return Container(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: ListView(
          controller: widget.scrollController,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Allocate Event Points',
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                CircleIconButton(
                  icon: Icons.close_rounded,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Select Event
            Text(
              'Select Event',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            eventsAsync.when(
              data: (events) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.borderSoft),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButtonFormField<Event>(
                    initialValue: _selectedEvent,
                    dropdownColor: p.card,
                    decoration: const InputDecoration(border: InputBorder.none, filled: false),
                    style: GoogleFonts.inter(color: p.textPrimary),
                    hint: Text('Choose Event', style: GoogleFonts.inter(color: p.textMuted)),
                    onChanged: (val) {
                      setState(() {
                        _selectedEvent = val;
                      });
                    },
                    validator: (v) => v == null ? 'Please select an event' : null,
                    items: events.map((e) {
                      return DropdownMenuItem(
                        value: e,
                        child: Text(e.name),
                      );
                    }).toList(),
                  ),
                ),
              ),
              loading: () => const Center(child: LinearProgressIndicator()),
              error: (e, _) => Text('Error loading events: $e', style: TextStyle(color: p.redFg)),
            ),
            const SizedBox(height: 16),

            // Select Branch
            Text(
              'Select Branch/Department',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.borderSoft),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedBranch,
                  dropdownColor: p.card,
                  decoration: const InputDecoration(border: InputBorder.none, filled: false),
                  style: GoogleFonts.inter(color: p.textPrimary),
                  hint: Text('Choose Department', style: GoogleFonts.inter(color: p.textMuted)),
                  onChanged: (val) {
                    setState(() {
                      _selectedBranch = val;
                    });
                  },
                  validator: (v) => v == null ? 'Please select a branch' : null,
                  items: _branches.map((b) {
                    return DropdownMenuItem(
                      value: b,
                      child: Text(b),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Select Position
            Text(
              'Result Position (Optional)',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.borderSoft),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButtonFormField<ResultPosition?>(
                  initialValue: _selectedPosition,
                  dropdownColor: p.card,
                  decoration: const InputDecoration(border: InputBorder.none, filled: false),
                  style: GoogleFonts.inter(color: p.textPrimary),
                  hint: Text('None / Custom Points', style: GoogleFonts.inter(color: p.textMuted)),
                  onChanged: _onPositionChanged,
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Custom Points'),
                    ),
                    ...ResultPosition.values.map((pos) {
                      return DropdownMenuItem(
                        value: pos,
                        child: Text('${pos.label} (+${pos.points} pts)'),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Enter Points
            Text(
              'Points To Award',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _pointsCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.inter(color: p.textPrimary),
              decoration: InputDecoration(
                hintText: 'Enter points quantity...',
                hintStyle: GoogleFonts.inter(color: p.textMuted),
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
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.iosBlue, width: 1.4),
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter points value';
                final pts = int.tryParse(v);
                if (pts == null || pts <= 0) return 'Points must be a positive integer';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Enter Reason
            Text(
              'Reason / Description',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _reasonCtrl,
              style: GoogleFonts.inter(color: p.textPrimary),
              decoration: InputDecoration(
                hintText: 'Awarded for winning Quiz, etc.',
                hintStyle: GoogleFonts.inter(color: p.textMuted),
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
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: p.iosBlue, width: 1.4),
                ),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a reason' : null,
              maxLines: 2,
            ),
            const SizedBox(height: 32),

            // Action Button
            ClayButton(
              height: 50,
              onPressed: _isSaving
                  ? null
                  : () async {
                      if (!_formKey.currentState!.validate()) return;
                      setState(() => _isSaving = true);
                      try {
                        final user = ref.read(currentProfileProvider);
                        final allocatedBy = user?.id ?? '';

                        await ref.read(adminControllerProvider).allocateEventPoints(
                              eventId: _selectedEvent!.id,
                              branch: _selectedBranch!,
                              studentId: null, // No individual student
                              teamId: null, // No team, only branch
                              points: int.parse(_pointsCtrl.text),
                              reason: _reasonCtrl.text.trim(),
                              position: _selectedPosition,
                              allocatedBy: allocatedBy,
                            );

                        if (context.mounted) {
                          Navigator.pop(context);
                          AppToast.success(context, 'Points allocated successfully');
                        }
                      } catch (e) {
                        setState(() => _isSaving = false);
                        if (context.mounted) {
                          AppToast.error(context, 'Failed to allocate points: $e');
                        }
                      }
                    },
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Award Points'),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
