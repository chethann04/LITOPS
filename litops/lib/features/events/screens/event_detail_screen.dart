import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';


import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/config/role_config.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/screens/dashboard_screen.dart' show ongoingEventsProvider;
import 'events_screen.dart' show eventsListProvider;

final eventDetailProvider = StreamProvider.family<Event, String>((ref, eventId) async* {
  Future<Event?> fetchEvent() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.events)
          .select()
          .eq('id', eventId)
          .maybeSingle();
      if (res != null) {
        return Event.fromJson(res);
      }
    } catch (e) {
      debugPrint('⚠️ [EventDetail] fetch error: $e');
    }
    return null;
  }

  // 1. Initial immediate REST fetch
  final initial = await fetchEvent();
  if (initial != null) yield initial;

  // 2. Automatic refresh loop every 3 seconds
  await for (final _ in Stream.periodic(const Duration(seconds: 3))) {
    final fresh = await fetchEvent();
    if (fresh != null) yield fresh;
  }
});

final eventRegistrationsCountProvider = StreamProvider.family<int, String>((ref, eventId) async* {
  Future<int> fetchCount() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.registrations)
          .select('id')
          .eq('event_id', eventId)
          .eq('is_cancelled', false);
      return (res as List).length;
    } catch (e) {
      debugPrint('⚠️ [EventRegistrations] fetch error: $e');
      return 0;
    }
  }

  // 1. Initial count
  yield await fetchCount();

  // 2. Continuous 3-second automatic refresh
  await for (final _ in Stream.periodic(const Duration(seconds: 3))) {
    yield await fetchCount();
  }
});

final eventAttendanceCountProvider = StreamProvider.family<int, String>((ref, eventId) async* {
  Future<int> fetchCount() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.attendance)
          .select('id')
          .eq('event_id', eventId);
      return (res as List).length;
    } catch (e) {
      debugPrint('⚠️ [EventAttendance] fetch error: $e');
      return 0;
    }
  }

  // 1. Initial count
  yield await fetchCount();

  // 2. Continuous 3-second automatic refresh
  await for (final _ in Stream.periodic(const Duration(seconds: 3))) {
    yield await fetchCount();
  }
});

class EventDetailScreen extends ConsumerStatefulWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  EventStatus? _optimisticStatus;
  bool _isUpdatingStatus = false;

  Future<void> _updateStatus(EventStatus newStatus, EventStatus currentStatus) async {
    if (_isUpdatingStatus || newStatus == currentStatus) return;
    setState(() {
      _isUpdatingStatus = true;
      _optimisticStatus = newStatus;
    });

    final previousStatus = currentStatus;
    final toastId = AppToast.startTask(
      context,
      'Updating to "${newStatus.label}"...',
      title: 'Updating Status',
      type: ToastType.updating,
    );
    try {
      bool updatedViaRpc = false;
      try {
        await SupabaseConfig.client.rpc(
          'update_event_status',
          params: {
            'p_event_id': widget.eventId,
            'p_status': newStatus.value,
          },
        );
        updatedViaRpc = true;
      } catch (rpcErr) {
        debugPrint('⚠️ update_event_status RPC fallback: $rpcErr');
      }

      if (!updatedViaRpc) {
        await SupabaseConfig.client
            .from(SupabaseTables.events)
            .update({
              'status': newStatus.value,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', widget.eventId);
      }

      ref.invalidate(eventDetailProvider(widget.eventId));
      ref.invalidate(eventsListProvider);
      ref.invalidate(ongoingEventsProvider);

      AppToast.finishTask(
        toastId,
        'Event status updated to "${newStatus.label}"',
        title: 'Status Updated',
        type: ToastType.success,
      );
    } catch (e) {
      debugPrint('Error updating event status: $e');
      if (mounted) {
        setState(() => _optimisticStatus = previousStatus);
      }
      AppToast.finishTask(
        toastId,
        'Failed to update event status: $e',
        title: 'Status Update Failed',
        type: ToastType.failed,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingStatus = false);
      }
    }
  }

  Future<void> _showStatusPickerSheet(EventStatus currentStatus) async {
    final p = context.palette;
    final newStatus = await showModalBottomSheet<EventStatus>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ClayCard(
        color: p.card,
        padding: EdgeInsets.fromLTRB(
          context.r.w(16),
          context.r.h(16),
          context.r.w(16),
          context.r.h(16) + context.r.bottomSafeArea,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Text(
              'Change Event Status',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w800,
                fontSize: context.r.sp(16),
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...EventStatus.values.map((status) {
              final isSelected = currentStatus == status;
              return Material(
                color: Colors.transparent,
                child: ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    status.label,
                    style: GoogleFonts.inter(
                      color: p.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  leading: Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? p.greenFg : p.textMuted,
                    size: 20,
                  ),
                  onTap: () => Navigator.pop(ctx, status),
                ),
              );
            }),
          ],
        ),
      ),
    );
    if (newStatus != null && newStatus != currentStatus) {
      await _updateStatus(newStatus, currentStatus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;
    final eventAsync = ref.watch(eventDetailProvider(eventId));
    final regCountAsync = ref.watch(eventRegistrationsCountProvider(eventId));
    final attCountAsync = ref.watch(eventAttendanceCountProvider(eventId));
    final RoleConfig roleConfig = ref.watch(roleConfigProvider);
    final canEdit = roleConfig.canCreateEvents ||
                    roleConfig.canManageEvents ||
                    roleConfig.canManageEventSchedule ||
                    roleConfig.isAdmin ||
                    roleConfig.year == 4;
    final canChangeStatus = roleConfig.canManageEvents || roleConfig.canManageEventSchedule;

    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Event Details',
        showBack: true,
        actions: [
          CircleIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onTap: () {
              ref.invalidate(eventDetailProvider(eventId));
              ref.invalidate(eventRegistrationsCountProvider(eventId));
              ref.invalidate(eventAttendanceCountProvider(eventId));
            },
          ),
          if (canChangeStatus) ...[
            const SizedBox(width: 8),
            IosMoreButton(
              tooltip: 'Event Actions',
              quickSegmentsBuilder: (ctx) => [
                IosMenuQuickSegment(
                  icon: Icons.monitor_rounded,
                  tooltip: 'Command Center',
                  onTap: () => context.push('/command-center/$eventId'),
                ),
                IosMenuQuickSegment(
                  icon: Icons.layers_rounded,
                  tooltip: 'Rounds',
                  onTap: () => context.push('/rounds/$eventId'),
                ),
                IosMenuQuickSegment(
                  icon: Icons.description_outlined,
                  tooltip: 'Report',
                  onTap: () => context.push('/reports/$eventId'),
                ),
              ],
              actionsBuilder: (ctx) => [
                IosMenuAction(
                  label: 'Change Status',
                  subtitle: 'Open, close, start, complete or publish',
                  icon: Icons.swap_horiz_rounded,
                  hasChevron: true,
                  onTap: () {
                    final event = eventAsync.value;
                    if (event != null) {
                      _showStatusPickerSheet(_optimisticStatus ?? event.status);
                    }
                  },
                ),
                if (roleConfig.canCreateEvents)
                  IosMenuAction(
                    label: 'Edit Event',
                    subtitle: 'Modify schedule, venue & rules',
                    icon: Icons.edit_outlined,
                    hasChevron: true,
                    onTap: () {
                      final event = eventAsync.value;
                      if (event != null) {
                        context.push('/events/$eventId/edit', extra: event);
                      }
                    },
                  ),
                if (roleConfig.canAssignMembers)
                  IosMenuAction(
                    label: 'Assign Crew',
                    icon: Icons.assignment_ind_outlined,
                    hasChevron: true,
                    onTap: () {
                      final event = eventAsync.value;
                      if (event != null) {
                        context.push('/assignments', extra: event);
                      }
                    },
                  ),
                IosMenuAction(
                  label: 'Duplicate Event',
                  icon: Icons.copy_rounded,
                  onTap: () => _duplicateEvent(context, ref),
                ),
                IosMenuAction(
                  label: 'Archive Event',
                  icon: Icons.archive_outlined,
                  onTap: () => _archiveEvent(context, ref),
                ),
                if (roleConfig.isAdmin)
                  IosMenuAction(
                    label: 'Delete Event',
                    icon: Icons.delete_outline_rounded,
                    isDestructive: true,
                    onTap: () => _deleteEvent(context, ref),
                  ),
              ],
            ),
          ],
        ],
      ),
      body: eventAsync.when(
        data: (event) {
          if (_optimisticStatus != null && event.status == _optimisticStatus) {
            _optimisticStatus = null;
          }
          final currentStatus = _optimisticStatus ?? event.status;
          final isOngoing = currentStatus == EventStatus.ongoing;
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(eventDetailProvider(eventId));
                    ref.invalidate(eventRegistrationsCountProvider(eventId));
                    ref.invalidate(eventAttendanceCountProvider(eventId));
                    try {
                      await ref.read(eventDetailProvider(eventId).future);
                    } catch (_) {}
                  },
                  color: p.iosBlue,
                  backgroundColor: p.card,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: context.r.pageInsets,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category and Status chips row
                      Row(
                        children: [
                          CategoryChip(category: event.category.value),
                          SizedBox(width: context.r.w(8)),
                          if (canChangeStatus)
                            Flexible(
                              child: GestureDetector(
                                onTap: () => _showStatusPickerSheet(currentStatus),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    StatusChip(label: currentStatus.label),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: p.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            StatusChip(label: currentStatus.label),
                        ],
                      ),
                      SizedBox(height: context.r.h(12)),

                      // Category Banner Block
                      Container(
                        height: context.r.h(120),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: p.strip,
                          borderRadius: BorderRadius.circular(context.r.radius(18)),
                          border: Border.all(color: p.borderSoft),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _getCategoryIcon(event.category),
                          color: AppTheme.getCategoryColor(event.category.value),
                          size: context.r.icon(40),
                        ),
                      ),
                      SizedBox(height: context.r.h(16)),

                      Text(
                        event.name,
                        style: GoogleFonts.inter(
                          fontSize: context.r.sp(22),
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      SizedBox(height: context.r.h(14)),

                      // Interactive Event Status Pipeline
                      IosAppear(
                        index: 1,
                        child: _EventStatusPipelineCard(
                          currentStatus: currentStatus,
                          canManage: canChangeStatus,
                          isUpdating: _isUpdatingStatus,
                          onSelectStatus: (targetStatus) {
                            if (targetStatus != currentStatus) {
                              _updateStatus(targetStatus, currentStatus);
                            }
                          },
                        ),
                      ),
                      SizedBox(height: context.r.h(14)),

                      // Tabs Layout
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildTabItem(context, 'Overview', true, null),
                            _buildTabItem(context, 'Participants', false, () => context.push('/events/$eventId/participants', extra: event)),
                            _buildTabItem(context, 'Rounds', false, () => context.push('/rounds/$eventId')),
                            _buildTabItem(context, 'Results', false, () => context.push('/results/score/$eventId')),
                          ],
                        ),
                      ),
                      SizedBox(height: context.r.h(12)),

                      // Description
                      if (event.description != null)
                        Text(
                          event.description!,
                          style: GoogleFonts.inter(
                            color: p.textSecondary,
                            fontSize: context.r.sp(12.5),
                            height: 1.5,
                          ),
                        ),
                      SizedBox(height: context.r.h(16)),

                      // Details Grid
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: context.r.isSmall ? 1 : 2,
                        crossAxisSpacing: context.r.w(8),
                        mainAxisSpacing: context.r.h(8),
                        childAspectRatio: context.r.isSmall ? 3.5 : 2.2,
                        children: [
                          _buildDetailStat(
                            context,
                            'VENUE',
                            event.venue ?? 'TBD',
                            onEdit: canEdit ? () => _showEditVenueDialog(context, event) : null,
                            editIcon: Icons.edit_location_alt_rounded,
                          ),
                          _buildDetailStat(
                            context,
                            'DATE',
                            event.eventDate != null ? AppUtils.formatDate(event.eventDate!) : 'TBD',
                            onEdit: canEdit ? () => _showEditDateDialog(context, event) : null,
                            editIcon: Icons.edit_calendar_rounded,
                          ),
                          _buildDetailStat(context, 'REGISTRATIONS', '${regCountAsync.value ?? 0}'),
                          _buildDetailStat(context, 'ATTENDED', '${attCountAsync.value ?? 0}'),
                          _buildDetailStat(context, 'TEAM SIZE', '${event.teamSize}'),
                          _buildDetailStat(context, 'CAPACITY', event.capacity != null ? '${event.capacity}' : 'Unlimited'),
                        ],
                      ),
                      SizedBox(height: context.r.h(16)),

                      // Rules collapsible card
                      if (event.rules != null)
                        ClayInsetCard(
                          borderRadius: context.r.radius(14),
                          padding: EdgeInsets.symmetric(horizontal: context.r.w(14), vertical: context.r.h(12)),
                          child: Theme(
                            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              title: Text(
                                'Rules & Eligibility',
                                style: GoogleFonts.inter(
                                  color: p.textPrimary,
                                  fontSize: context.r.sp(12.5),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              iconColor: p.textSecondary,
                              collapsedIconColor: p.textSecondary,
                              tilePadding: EdgeInsets.zero,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(top: context.r.h(8.0)),
                                  child: Text(
                                    event.rules!,
                                    style: GoogleFonts.inter(
                                      color: p.textSecondary,
                                      fontSize: context.r.sp(12),
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      SizedBox(height: context.r.h(16)),

                      // Operation quick link buttons
                      _buildOperationButton(
                        context,
                        'Waiting List',
                        Icons.hourglass_empty_rounded,
                        () => context.push('/waiting-list/$eventId'),
                        iconColor: const Color(0xFFD97706),
                      ),
                      _buildOperationButton(
                        context,
                        'Results Board',
                        Icons.emoji_events_rounded,
                        () => context.push('/results/score/$eventId'),
                        iconColor: const Color(0xFFB45309),
                      ),
                    ],
                  ),
                ),
              ),
            ),

              // Bottom Action Bar with Complete Event Lifecycle
              Container(
                padding: EdgeInsets.all(context.r.w(16)),
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border(
                    top: BorderSide(color: p.borderSoft, width: 1.0),
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Stage 1: Upcoming or Draft
                      if ((currentStatus == EventStatus.upcoming || currentStatus == EventStatus.draft) && canChangeStatus) ...[
                        ClayButton(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _updateStatus(EventStatus.registrationOpen, currentStatus),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_isUpdatingStatus)
                                SizedBox(
                                  width: context.r.icon(16),
                                  height: context.r.icon(16),
                                  child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDarkFg),
                                )
                              else ...[
                                Icon(Icons.how_to_reg_rounded, size: context.r.icon(16)),
                                SizedBox(width: context.r.w(8)),
                                const Text('Open Registrations'),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: context.r.h(6)),
                        Text(
                          'Tap to open registrations for students and members',
                          style: GoogleFonts.inter(
                            color: p.textMuted,
                            fontSize: context.r.sp(10.5),
                          ),
                        ),
                      ]
                      // Stage 2: Registration Open
                      else if (currentStatus == EventStatus.registrationOpen) ...[
                        ClayButton(
                          onPressed: () => context.push('/registration', extra: event),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.qr_code_scanner, size: context.r.icon(16)),
                              SizedBox(width: context.r.w(8)),
                              const Text('Scan QR / Register Now'),
                            ],
                          ),
                        ),
                        if (canChangeStatus) ...[
                          SizedBox(height: context.r.h(8)),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: p.amberFg.withValues(alpha: 0.45)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: EdgeInsets.symmetric(vertical: context.r.h(10)),
                              ),
                              onPressed: _isUpdatingStatus
                                  ? null
                                  : () => _updateStatus(EventStatus.registrationClosed, currentStatus),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_isUpdatingStatus)
                                    SizedBox(
                                      width: context.r.icon(14),
                                      height: context.r.icon(14),
                                      child: CircularProgressIndicator(strokeWidth: 2, color: p.amberFg),
                                    )
                                  else ...[
                                    Icon(Icons.lock_clock_rounded, size: context.r.icon(14), color: p.amberFg),
                                    SizedBox(width: context.r.w(6)),
                                    Text(
                                      'Close Registration',
                                      style: GoogleFonts.inter(
                                        color: p.amberFg,
                                        fontWeight: FontWeight.w700,
                                        fontSize: context.r.sp(12),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                        SizedBox(height: context.r.h(6)),
                        Text(
                          'Registration Open · Any member can register participants',
                          style: GoogleFonts.inter(
                            color: p.textMuted,
                            fontSize: context.r.sp(10.5),
                          ),
                        ),
                      ]
                      // Stage 3: Registration Closed
                      else if (currentStatus == EventStatus.registrationClosed) ...[
                        if (canChangeStatus) ...[
                          ClayButton(
                            onPressed: _isUpdatingStatus
                                ? null
                                : () => _updateStatus(EventStatus.ongoing, currentStatus),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_isUpdatingStatus)
                                  SizedBox(
                                    width: context.r.icon(16),
                                    height: context.r.icon(16),
                                    child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDarkFg),
                                  )
                                else ...[
                                  Icon(Icons.play_circle_fill_rounded, size: context.r.icon(18), color: p.accentDarkFg),
                                  SizedBox(width: context.r.w(8)),
                                  const Text('Start Event (Ongoing)'),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(height: context.r.h(6)),
                          Text(
                            'Registration closed · Tap to transition event to Ongoing',
                            style: GoogleFonts.inter(
                              color: p.textMuted,
                              fontSize: context.r.sp(10.5),
                            ),
                          ),
                        ] else ...[
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(vertical: context.r.h(12)),
                            decoration: BoxDecoration(
                              color: p.subtle,
                              borderRadius: BorderRadius.circular(context.r.radius(12)),
                              border: Border.all(color: p.borderSoft),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.lock_rounded, size: context.r.icon(15), color: p.textMuted),
                                SizedBox(width: context.r.w(6)),
                                Text(
                                  'Registration Closed — No New Registrations',
                                  style: GoogleFonts.inter(
                                    color: p.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: context.r.sp(12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ]
                      // Stage 4: Ongoing Event
                      else if (isOngoing) ...[
                        if (canChangeStatus) ...[
                          ClayButton(
                            onPressed: _isUpdatingStatus
                                ? null
                                : () => _updateStatus(EventStatus.completed, currentStatus),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (_isUpdatingStatus)
                                  SizedBox(
                                    width: context.r.icon(16),
                                    height: context.r.icon(16),
                                    child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDarkFg),
                                  )
                                else ...[
                                  Icon(Icons.task_alt_rounded, size: context.r.icon(18), color: p.accentDarkFg),
                                  SizedBox(width: context.r.w(8)),
                                  const Text('Complete Event'),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(height: context.r.h(6)),
                          Text(
                            'Event is live · Tap when rounds conclude to mark Completed',
                            style: GoogleFonts.inter(
                              color: p.textMuted,
                              fontSize: context.r.sp(10.5),
                            ),
                          ),
                        ] else ...[
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(vertical: context.r.h(12)),
                            decoration: BoxDecoration(
                              color: p.blueBg,
                              borderRadius: BorderRadius.circular(context.r.radius(12)),
                              border: Border.all(color: p.iosBlue.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.play_circle_fill_rounded, size: context.r.icon(16), color: p.blueFg),
                                SizedBox(width: context.r.w(6)),
                                Text(
                                  'Event Live & Ongoing — Registration Closed',
                                  style: GoogleFonts.inter(
                                    color: p.blueFg,
                                    fontWeight: FontWeight.w700,
                                    fontSize: context.r.sp(12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ]
                      // Stage 5: Completed Event -> Publish Results enabled!
                      else if (currentStatus == EventStatus.completed) ...[
                        if (roleConfig.canManageResults || canChangeStatus) ...[
                          ClayButton(
                            onPressed: () => context.push('/results/score/$eventId'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.emoji_events, size: context.r.icon(18), color: p.accentDarkFg),
                                SizedBox(width: context.r.w(8)),
                                const Text('Publish Results'),
                              ],
                            ),
                          ),
                          SizedBox(height: context.r.h(6)),
                          Text(
                            'Event completed · Assign 1st, 2nd, 3rd, or custom positions to publish',
                            style: GoogleFonts.inter(
                              color: p.textMuted,
                              fontSize: context.r.sp(10.5),
                            ),
                          ),
                        ],
                      ]
                      // Stage 6: Results Published
                      else if (currentStatus == EventStatus.resultsPublished) ...[
                        if (roleConfig.canManageResults || canChangeStatus) ...[
                          ClayButton(
                            onPressed: () => context.push('/results/score/$eventId'),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.emoji_events, size: context.r.icon(18), color: p.accentDarkFg),
                                SizedBox(width: context.r.w(8)),
                                const Text('Edit & Re-Publish Results'),
                              ],
                            ),
                          ),
                          SizedBox(height: context.r.h(6)),
                          Text(
                            'Results published · Tap to edit positions or points',
                            style: GoogleFonts.inter(
                              color: p.greenFg,
                              fontSize: context.r.sp(10.5),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ]
                      // Stage 7: Archived -> Restore to Draft
                      else if (currentStatus == EventStatus.archived && canChangeStatus) ...[
                        ClayButton(
                          onPressed: _isUpdatingStatus
                              ? null
                              : () => _updateStatus(EventStatus.draft, currentStatus),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.restore_rounded, size: context.r.icon(18), color: p.accentDarkFg),
                              SizedBox(width: context.r.w(8)),
                              const Text('Restore Event to Draft'),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () {
            ref.invalidate(eventDetailProvider(eventId));
            ref.invalidate(eventRegistrationsCountProvider(eventId));
            ref.invalidate(eventAttendanceCountProvider(eventId));
          },
        ),
      ),
    );
  }

  Widget _buildTabItem(BuildContext context, String text, bool active, VoidCallback? onTap) {
    final r = Responsive(context);
    final p = context.palette;
    final content = Container(
      margin: EdgeInsets.only(right: r.w(6)),
      padding: EdgeInsets.symmetric(horizontal: r.w(14), vertical: r.h(8)),
      decoration: BoxDecoration(
        color: active ? p.accentDark : p.subtle,
        borderRadius: BorderRadius.circular(r.radius(12)),
        border: Border.all(color: active ? p.accentDark : p.borderSoft),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: active ? p.accentDarkFg : p.textSecondary,
          fontWeight: active ? FontWeight.w700 : FontWeight.w600,
          fontSize: r.sp(11),
        ),
      ),
    );
    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: content);
    }
    return content;
  }

  Future<void> _showEditVenueDialog(BuildContext context, Event event) async {
    final r = Responsive(context);
    final p = context.palette;
    final controller = TextEditingController(text: event.venue ?? '');
    final commonVenues = [
      'Auditorium',
      'Open Air Theatre (OAT)',
      'Main Stage',
      'Seminar Hall 1',
      'Seminar Hall 2',
      'Sports Complex',
      'Mechanical Block',
      'Library Hall',
    ];

    await showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(r.radius(22)),
                side: BorderSide(color: p.borderSoft, width: 1.2),
              ),
              titlePadding: EdgeInsets.fromLTRB(r.w(20), r.h(20), r.w(20), r.h(10)),
              contentPadding: EdgeInsets.symmetric(horizontal: r.w(20)),
              actionsPadding: EdgeInsets.fromLTRB(r.w(16), r.h(12), r.w(16), r.h(16)),
              title: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(r.w(8)),
                    decoration: BoxDecoration(
                      color: p.blueBg,
                      borderRadius: BorderRadius.circular(r.radius(10)),
                    ),
                    child: Icon(Icons.location_on_rounded, color: p.iosBlue, size: r.icon(20)),
                  ),
                  SizedBox(width: r.w(12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Venue',
                          style: GoogleFonts.inter(
                            fontSize: r.sp(16),
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          event.name,
                          style: GoogleFonts.inter(
                            fontSize: r.sp(11.5),
                            color: p.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: r.h(8)),
                    Text(
                      'VENUE LOCATION',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(10),
                        fontWeight: FontWeight.w700,
                        color: p.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: r.h(8)),
                    TextField(
                      controller: controller,
                      style: GoogleFonts.inter(color: p.textPrimary, fontSize: r.sp(13.5)),
                      decoration: InputDecoration(
                        hintText: 'Enter venue (e.g. Auditorium, OAT)',
                        hintStyle: TextStyle(color: p.textMuted),
                        filled: true,
                        fillColor: p.subtle,
                        prefixIcon: Icon(Icons.place_outlined, color: p.iosBlue, size: 20),
                        suffixIcon: controller.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear, color: p.textMuted, size: 18),
                                onPressed: () {
                                  controller.clear();
                                  setDialogState(() {});
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(r.radius(12)),
                          borderSide: BorderSide(color: p.borderSoft),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(r.radius(12)),
                          borderSide: BorderSide(color: p.borderSoft),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(r.radius(12)),
                          borderSide: BorderSide(color: p.iosBlue, width: 1.5),
                        ),
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    SizedBox(height: r.h(12)),
                    Text(
                      'Quick suggestions:',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(10.5),
                        color: p.textSecondary,
                      ),
                    ),
                    SizedBox(height: r.h(8)),
                    Wrap(
                      spacing: r.w(6),
                      runSpacing: r.h(6),
                      children: commonVenues.map((v) {
                        final isSelected = controller.text.trim() == v;
                        return ChoiceChip(
                          label: Text(v),
                          labelStyle: GoogleFonts.inter(
                            fontSize: r.sp(10.5),
                            color: isSelected ? p.accentDarkFg : p.textPrimary,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                          selected: isSelected,
                          selectedColor: p.accentDark,
                          backgroundColor: p.subtle,
                          side: BorderSide(color: isSelected ? p.accentDark : p.borderSoft),
                          onSelected: (selected) {
                            controller.text = selected ? v : '';
                            setDialogState(() {});
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(
                      color: p.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: r.sp(13),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final newVenue = controller.text.trim();
                          setDialogState(() => saving = true);
                          try {
                            await SupabaseConfig.client
                                .from(SupabaseTables.events)
                                .update({
                                  'venue': newVenue.isEmpty ? null : newVenue,
                                  'updated_at': DateTime.now().toIso8601String(),
                                })
                                .eq('id', event.id);

                            ref.invalidate(eventDetailProvider(event.id));
                            ref.invalidate(eventsListProvider);

                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                            }
                            if (context.mounted) {
                              AppToast.success(
                                context,
                                'Venue updated to "${newVenue.isEmpty ? "TBD" : newVenue}"',
                                title: '📍 Venue Updated',
                              );
                            }
                          } catch (err) {
                            setDialogState(() => saving = false);
                            if (context.mounted) {
                              AppToast.failed(
                                context,
                                'Failed to update venue: $err',
                                title: 'Update Failed',
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.accentDark,
                    foregroundColor: p.accentDarkFg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: EdgeInsets.symmetric(horizontal: r.w(16), vertical: r.h(10)),
                  ),
                  child: saving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDarkFg),
                        )
                      : Text(
                          'Save Venue',
                          style: GoogleFonts.inter(
                            color: p.accentDarkFg,
                            fontWeight: FontWeight.w700,
                            fontSize: r.sp(13),
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showEditDateDialog(BuildContext context, Event event) async {
    final r = Responsive(context);
    final p = context.palette;
    DateTime selectedDate = event.eventDate ?? DateTime.now();
    TimeOfDay? selectedTime;
    if (event.eventTime != null && event.eventTime!.isNotEmpty) {
      try {
        final parts = event.eventTime!.split(':');
        selectedTime = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      } catch (_) {}
    }

    await showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(r.radius(22)),
                side: BorderSide(color: p.borderSoft, width: 1.2),
              ),
              titlePadding: EdgeInsets.fromLTRB(r.w(20), r.h(20), r.w(20), r.h(10)),
              contentPadding: EdgeInsets.symmetric(horizontal: r.w(20)),
              actionsPadding: EdgeInsets.fromLTRB(r.w(16), r.h(12), r.w(16), r.h(16)),
              title: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(r.w(8)),
                    decoration: BoxDecoration(
                      color: p.blueBg,
                      borderRadius: BorderRadius.circular(r.radius(10)),
                    ),
                    child: Icon(Icons.calendar_month_rounded, color: p.iosBlue, size: r.icon(20)),
                  ),
                  SizedBox(width: r.w(12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Date & Time',
                          style: GoogleFonts.inter(
                            fontSize: r.sp(16),
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          event.name,
                          style: GoogleFonts.inter(
                            fontSize: r.sp(11.5),
                            color: p.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: r.h(8)),
                    Text(
                      'EVENT DATE',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(10),
                        fontWeight: FontWeight.w700,
                        color: p.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: r.h(8)),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          useRootNavigator: true,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(r.radius(12)),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: r.w(14), vertical: r.h(12)),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(r.radius(12)),
                          border: Border.all(color: p.borderSoft),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.event, color: p.iosBlue, size: 20),
                                SizedBox(width: r.w(10)),
                                Text(
                                  AppUtils.formatDate(selectedDate),
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontSize: r.sp(13.5),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Change',
                              style: GoogleFonts.inter(
                                color: p.iosBlue,
                                fontSize: r.sp(12),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                    SizedBox(height: r.h(16)),
                    Text(
                      'EVENT TIME (OPTIONAL)',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(10),
                        fontWeight: FontWeight.w700,
                        color: p.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: r.h(8)),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () async {
                        final picked = await showTimePicker(
                          context: ctx,
                          useRootNavigator: true,
                          initialTime: selectedTime ?? const TimeOfDay(hour: 10, minute: 0),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedTime = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(r.radius(12)),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: r.w(14), vertical: r.h(12)),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(r.radius(12)),
                          border: Border.all(color: p.borderSoft),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.access_time_rounded, color: p.iosBlue, size: 20),
                                SizedBox(width: r.w(10)),
                                Text(
                                  selectedTime != null
                                      ? selectedTime!.format(context)
                                      : (event.eventTime ?? 'Not specified'),
                                  style: GoogleFonts.inter(
                                    color: selectedTime != null || event.eventTime != null ? p.textPrimary : p.textMuted,
                                    fontSize: r.sp(13.5),
                                    fontWeight: selectedTime != null || event.eventTime != null ? FontWeight.w700 : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              selectedTime != null || event.eventTime != null ? 'Change' : 'Set Time',
                              style: GoogleFonts.inter(
                                color: p.iosBlue,
                                fontSize: r.sp(12),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.inter(
                      color: p.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: r.sp(13),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          setDialogState(() => saving = true);
                          try {
                            final dateStr = selectedDate.toIso8601String().split('T').first;
                            final timeStr = selectedTime != null
                                ? '${selectedTime!.hour.toString().padLeft(2, '0')}:${selectedTime!.minute.toString().padLeft(2, '0')}'
                                : event.eventTime;

                            await SupabaseConfig.client
                                .from(SupabaseTables.events)
                                .update({
                                  'event_date': dateStr,
                                  'event_time': timeStr,
                                  'updated_at': DateTime.now().toIso8601String(),
                                })
                                .eq('id', event.id);

                            ref.invalidate(eventDetailProvider(event.id));
                            ref.invalidate(eventsListProvider);

                            if (ctx.mounted) {
                              Navigator.pop(ctx);
                            }
                            if (context.mounted) {
                              AppToast.success(
                                context,
                                'Date updated to ${AppUtils.formatDate(selectedDate)}',
                                title: '📅 Date Updated',
                              );
                            }
                          } catch (err) {
                            setDialogState(() => saving = false);
                            if (context.mounted) {
                              AppToast.failed(
                                context,
                                'Failed to update date: $err',
                                title: 'Update Failed',
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.accentDark,
                    foregroundColor: p.accentDarkFg,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: EdgeInsets.symmetric(horizontal: r.w(16), vertical: r.h(10)),
                  ),
                  child: saving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDarkFg),
                        )
                      : Text(
                          'Save Date & Time',
                          style: GoogleFonts.inter(
                            color: p.accentDarkFg,
                            fontWeight: FontWeight.w700,
                            fontSize: r.sp(13),
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDetailStat(
    BuildContext context,
    String label,
    String value, {
    VoidCallback? onEdit,
    IconData? editIcon,
  }) {
    final r = Responsive(context);
    final p = context.palette;
    final cardContent = Container(
      padding: EdgeInsets.all(r.w(12)),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(r.radius(16)),
        border: Border.all(
          color: onEdit != null ? p.iosBlue.withValues(alpha: 0.35) : p.borderSoft,
          width: 1,
        ),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: r.sp(9),
                  fontWeight: FontWeight.w700,
                  color: p.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
              if (onEdit != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      editIcon ?? Icons.edit_rounded,
                      size: r.icon(11),
                      color: p.iosBlue,
                    ),
                    SizedBox(width: r.w(3)),
                    Text(
                      'Edit',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(9),
                        fontWeight: FontWeight.w700,
                        color: p.iosBlue,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          SizedBox(height: r.h(2)),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: r.sp(12.5),
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (onEdit != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(r.radius(14)),
          child: cardContent,
        ),
      );
    }

    return cardContent;
  }

  Widget _buildOperationButton(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onTap, {
    Color? iconColor,
  }) {
    final r = context.r;
    return Padding(
      padding: EdgeInsets.only(bottom: r.h(10)),
      child: ClayButton(
        isGhost: true,
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: r.icon(16), color: iconColor),
            SizedBox(width: r.w(8)),
            Text(label),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(EventCategory category) {
    switch (category) {
      case EventCategory.balwaan:
        return Icons.fitness_center;
      case EventCategory.buddhimaan:
        return Icons.lightbulb_outline;
      case EventCategory.darpan:
        return Icons.mic_none;
      case EventCategory.kalakruthi:
        return Icons.palette_outlined;
    }
  }

  Future<void> _duplicateEvent(BuildContext context, WidgetRef ref) async {
    final event = ref.read(eventDetailProvider(widget.eventId)).value;
    if (event == null) return;
    final client = SupabaseConfig.client;
    final userId = ref.read(authStateProvider).profile!.id;
    await client.from(SupabaseTables.events).insert({
      ...event.toJson(),
      'id': null,
      'title': '${event.name} (Copy)',
      'status': 'draft',
      'created_by': userId,
    });
    if (context.mounted) {
      AppToast.success(context, 'Event duplicated successfully', title: 'Duplicated');
      ref.invalidate(eventDetailProvider(widget.eventId));
    }
  }

  Future<void> _archiveEvent(BuildContext context, WidgetRef ref) async {
    await SupabaseConfig.client.from(SupabaseTables.events).update({'status': 'archived'}).eq('id', widget.eventId);
    if (context.mounted) {
      AppToast.success(context, 'Event archived successfully', title: 'Archived');
      ref.invalidate(eventDetailProvider(widget.eventId));
    }
  }

  Future<void> _deleteEvent(BuildContext context, WidgetRef ref) async {
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Delete Event',
      message: 'Are you sure? This action cannot be undone.',
      confirmText: 'Delete',
      confirmColor: LitColors.coral,
      onConfirm: () {},
    );
    if (confirm == true) {
      await SupabaseConfig.client.from(SupabaseTables.events).delete().eq('id', widget.eventId);
      if (context.mounted) {
        context.go('/events');
      }
    }
  }
}

class _PipelineStage {
  final EventStatus status;
  final String shortLabel;
  final IconData icon;
  final Color color;

  const _PipelineStage({
    required this.status,
    required this.shortLabel,
    required this.icon,
    required this.color,
  });
}

class _EventStatusPipelineCard extends StatelessWidget {
  final EventStatus currentStatus;
  final bool canManage;
  final bool isUpdating;
  final ValueChanged<EventStatus> onSelectStatus;

  static const List<_PipelineStage> _stages = [
    _PipelineStage(
      status: EventStatus.draft,
      shortLabel: 'Draft',
      icon: Icons.edit_note_rounded,
      color: Color(0xFF6366F1), // Indigo
    ),
    _PipelineStage(
      status: EventStatus.upcoming,
      shortLabel: 'Upcoming',
      icon: Icons.schedule_rounded,
      color: Color(0xFF111114), // Monochrome Ink
    ),
    _PipelineStage(
      status: EventStatus.registrationOpen,
      shortLabel: 'Reg Open',
      icon: Icons.how_to_reg_rounded,
      color: Color(0xFF16A34A), // Emerald
    ),
    _PipelineStage(
      status: EventStatus.registrationClosed,
      shortLabel: 'Reg Closed',
      icon: Icons.lock_outline_rounded,
      color: Color(0xFFD97706), // Amber
    ),
    _PipelineStage(
      status: EventStatus.ongoing,
      shortLabel: 'Ongoing',
      icon: Icons.play_arrow_rounded,
      color: Color(0xFFE11D48), // Live Coral/Rose
    ),
    _PipelineStage(
      status: EventStatus.completed,
      shortLabel: 'Completed',
      icon: Icons.check_circle_outline_rounded,
      color: Color(0xFF0D9488), // Teal
    ),
    _PipelineStage(
      status: EventStatus.resultsPublished,
      shortLabel: 'Published',
      icon: Icons.emoji_events_rounded,
      color: Color(0xFFB45309), // Gold
    ),
  ];

  const _EventStatusPipelineCard({
    required this.currentStatus,
    required this.canManage,
    required this.isUpdating,
    required this.onSelectStatus,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isArchived = currentStatus == EventStatus.archived;
    final activeIndex = _stages.indexWhere((s) => s.status == currentStatus);
    final hasNext = !isArchived && activeIndex >= 0 && activeIndex < _stages.length - 1;
    final nextStage = hasNext ? _stages[activeIndex + 1] : null;

    return ClayCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'EVENT PIPELINE',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: p.textMuted,
                ),
              ),
              const SizedBox(width: 8),
              if (isArchived)
                StatusChip(label: 'Archived', color: p.textSecondary)
              else if (activeIndex >= 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: p.strip,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Step ${activeIndex + 1} of ${_stages.length}',
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              const Spacer(),
              if (isUpdating)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.iosBlue,
                  ),
                )
              else if (canManage)
                Text(
                  'Tap stage',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: p.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(_stages.length * 2 - 1, (i) {
                if (i.isOdd) {
                  final leftIndex = i ~/ 2;
                  final lineCompleted = !isArchived && activeIndex > leftIndex;
                  return Padding(
                    padding: const EdgeInsets.only(top: 15),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      width: 24,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: lineCompleted ? p.greenFg : p.borderStrong,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  );
                }

                final idx = i ~/ 2;
                final stage = _stages[idx];
                final isCompleted = !isArchived && activeIndex > idx;
                final isCurrent = !isArchived && activeIndex == idx;

                final Color nodeBg = isCurrent
                    ? stage.color
                    : isCompleted
                        ? stage.color.withValues(alpha: 0.18)
                        : p.strip;
                final Color nodeFg = isCurrent
                    ? Colors.white
                    : isCompleted
                        ? stage.color
                        : p.textMuted;
                final Color borderColor = isCurrent
                    ? stage.color
                    : isCompleted
                        ? stage.color.withValues(alpha: 0.55)
                        : p.borderStrong;

                return GestureDetector(
                  onTap: (!canManage || isUpdating || isCurrent)
                      ? null
                      : () => onSelectStatus(stage.status),
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 62,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          width: isCurrent ? 32 : 30,
                          height: isCurrent ? 32 : 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: nodeBg,
                            border: Border.all(
                              color: borderColor,
                              width: isCurrent ? 2.0 : 1.0,
                            ),
                            boxShadow: isCurrent
                                ? [
                                    BoxShadow(
                                      color: stage.color.withValues(alpha: 0.30),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Icon(
                            isCompleted ? Icons.check_rounded : stage.icon,
                            size: 16,
                            color: nodeFg,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          stage.shortLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: isCurrent
                                ? FontWeight.w700
                                : isCompleted
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                            color: isCurrent
                                ? stage.color
                                : isCompleted
                                    ? stage.color
                                    : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          if (canManage && (nextStage != null || isArchived)) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: p.borderSoft),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isArchived
                        ? 'Event is archived. Restore to resume lifecycle.'
                        : 'Next: ${nextStage!.status.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: isUpdating
                      ? null
                      : () => onSelectStatus(
                            isArchived ? EventStatus.draft : nextStage!.status,
                          ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isUpdating ? p.strip : p.accentDark,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isArchived ? 'Restore' : 'Advance',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isUpdating ? p.textMuted : p.accentDarkFg,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isArchived
                              ? Icons.restore_rounded
                              : Icons.arrow_forward_rounded,
                          size: 13,
                          color: isUpdating ? p.textMuted : p.accentDarkFg,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
