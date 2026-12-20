import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/enums/enums.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/theme/theme.dart';
import '../../admin/providers/admin_providers.dart';
import '../../admin/screens/points_management_screen.dart'; // for adminEventsProvider
import '../providers/scheduling_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';

class EventSchedulingScreen extends ConsumerStatefulWidget {
  const EventSchedulingScreen({super.key});

  @override
  ConsumerState<EventSchedulingScreen> createState() =>
      _EventSchedulingScreenState();
}

class _EventSchedulingScreenState extends ConsumerState<EventSchedulingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Event? _focusedEvent;
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);
  }

  void _handleTabChange() {
    if (_tabController.indexIsChanging) {
      setState(() {
        _currentTabIndex = _tabController.index;
      });
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(adminEventsProvider);
    final p = context.palette;

    return Scaffold(
      appBar: LitLifeAppBar(
        title: 'Event Operations & Scheduling',
        showBack: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: p.iosBlue,
          labelColor: p.textPrimary,
          unselectedLabelColor: p.textMuted,
          dividerColor: p.borderSoft,
          labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 12),
          tabs: const [
            Tab(text: 'Schedules', icon: Icon(Icons.calendar_month_rounded)),
            Tab(
                text: 'Staff Assignments',
                icon: Icon(Icons.assignment_ind_rounded)),
            Tab(text: 'Branch Limits', icon: Icon(Icons.rule_folder_rounded)),
          ],
        ),
      ),
      extendBody: true,
      backgroundColor: p.canvas,
      body: eventsAsync.when(
        data: (events) {
          if (events.isEmpty) {
            return const EmptyView(
              icon: Icons.event_busy_rounded,
              title: 'No events registered',
              subtitle: 'Ensure events are loaded in the database first.',
            );
          }

          // If no event is focused yet, default to the first one
          _focusedEvent ??= events.first;

          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Schedules list & creation
              _buildSchedulesTab(events),

              // Tab 2: Assignments for focused event
              _buildAssignmentsTab(events),

              // Tab 3: Branch constraints
              _buildConstraintsTab(events),
            ],
          );
        },
        loading: () =>
            const LoadingView(message: 'Loading operation database...'),
        error: (e, _) => ErrorView(
          message: 'Failed to load operation database: $e',
          onRetry: () => ref.invalidate(adminEventsProvider),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: _currentTabIndex == 0
          ? Padding(
              padding: EdgeInsets.only(bottom: context.r.h(100)),
              child: FloatingActionButton(
                onPressed: () =>
                    _showScheduleForm(context, eventsAsync.valueOrNull ?? []),
                backgroundColor: p.accentDark,
                foregroundColor: p.accentDarkFg,
                elevation: 4,
                shape: const CircleBorder(),
                child: const Icon(Icons.add_rounded),
              ),
            )
          : null,
    );
  }

  // ============================================================================
  // TAB 1: SCHEDULES LIST
  // ============================================================================
  Widget _buildSchedulesTab(List<Event> events) {
    final schedulesAsync = ref.watch(eventSchedulesProvider);

    return schedulesAsync.when(
      data: (schedules) {
        if (schedules.isEmpty) {
          return const EmptyView(
            icon: Icons.date_range_rounded,
            title: 'No schedules registered',
            subtitle: 'Tap the + button to configure dates and venues.',
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: schedules.length,
          itemBuilder: (context, index) {
            final schedule = schedules[index];
            return _buildScheduleCard(schedule, events);
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text('Error loading schedules: $e',
            style: const TextStyle(color: Colors.redAccent)),
      ),
    );
  }

  Widget _buildScheduleCard(EventSchedule schedule, List<Event> events) {
    final dateStr =
        DateFormat('EEE, MMM d, yyyy').format(schedule.scheduleDate);
    final isParallel = schedule.isParallel;

    return ClayCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16.0),
      borderRadius: 22,
      child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                        Text(
                        schedule.eventName ?? 'Unknown Event',
                        style: GoogleFonts.inter(
                          color: context.palette.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isParallel) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: context.palette.amberBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'PARALLEL',
                            style: GoogleFonts.inter(
                              color: context.palette.amberFg,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          color: context.palette.textMuted, size: 14),
                      const SizedBox(width: 4),
                      Text(schedule.venue,
                          style: TextStyle(
                              color: context.palette.textSecondary, fontSize: 12)),
                      const SizedBox(width: 16),
                      Icon(Icons.access_time_rounded,
                          color: context.palette.textMuted, size: 14),
                      const SizedBox(width: 4),
                      Text(
                        '${schedule.startTime.substring(0, 5)} - ${schedule.endTime.substring(0, 5)}',
                        style: TextStyle(
                            color: context.palette.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.calendar_month_outlined,
                          color: context.palette.textMuted, size: 14),
                      const SizedBox(width: 4),
                      Text(dateStr,
                          style: TextStyle(
                              color: context.palette.textMuted, fontSize: 11)),
                    ],
                  ),
                  if (schedule.coordinatorName != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Coordinator: ${schedule.coordinatorName}',
                      style: GoogleFonts.inter(
                        color: context.palette.iosBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IosMoreButton(
              size: 36,
              tooltip: 'Slot Actions',
              actionsBuilder: (menuCtx) => [
                IosMenuAction(
                  label: 'Edit Slot',
                  subtitle: 'Modify timing, venue & coordinator',
                  icon: Icons.edit_outlined,
                  hasChevron: true,
                  onTap: () =>
                      _showScheduleForm(context, events, schedule: schedule),
                ),
                IosMenuAction(
                  label: 'Remove Slot',
                  icon: Icons.delete_outline_rounded,
                  isDestructive: true,
                  onTap: () => _confirmDeleteSchedule(schedule.id),
                ),
              ],
            ),
          ],
      ),
    );
  }

  void _confirmDeleteSchedule(String id) {
    ConfirmDialog.show(
      context,
      title: 'Remove Event Schedule',
      message: 'Are you sure you want to cancel and delete this schedule slot?',
      confirmText: 'Remove',
      confirmColor: Colors.redAccent,
      onConfirm: () async {
        try {
          await ref.read(schedulingControllerProvider).deleteEventSchedule(id);
          AppToast.success(context, 'Schedule removed successfully');
        } catch (e) {
          AppToast.error(context, 'Failed to delete schedule: $e');
        }
      },
    );
  }

  void _showScheduleForm(BuildContext context, List<Event> events,
      {EventSchedule? schedule}) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: context.palette.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: context.palette.borderSoft)),
          title: Text(
            schedule != null ? 'Edit Schedule Slot' : 'Create Schedule Slot',
            style: GoogleFonts.inter(
                color: context.palette.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.85,
            child: _ScheduleForm(events: events, schedule: schedule),
          ),
        );
      },
    );
  }

  // ============================================================================
  // TAB 2: STAFF ASSIGNMENTS
  // ============================================================================
  Widget _buildAssignmentsTab(List<Event> events) {
    final roleConfig = ref.watch(roleConfigProvider);
    final isAuthorized = roleConfig.canAssignMembers;

    final assignmentsAsync =
        ref.watch(eventAssignmentsProvider(_focusedEvent!.id));
    final membersAsync = ref.watch(memberListProvider);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Selected Event Picker
          _buildFocusedEventHeader(events),
          const SizedBox(height: 16),

          // Action Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Assigned Crew members',
                style: GoogleFonts.inter(
                    color: context.palette.textSecondary, fontWeight: FontWeight.w700),
              ),
              if (isAuthorized)
                membersAsync.when(
                  data: (members) => TextButton.icon(
                    onPressed: () => _showAddAssignmentDialog(members),
                    icon: Icon(Icons.person_add_alt_1_rounded,
                        color: context.palette.greenFg, size: 16),
                    label: Text('Assign Crew',
                        style: GoogleFonts.inter(
                            color: context.palette.greenFg,
                            fontWeight: FontWeight.w600)),
                  ),
                  loading: () => const SizedBox(),
                  error: (_, __) => const SizedBox(),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Crew List
          Expanded(
            child: assignmentsAsync.when(
              data: (assignments) {
                if (assignments.isEmpty) {
                  return const EmptyView(
                    icon: Icons.assignment_turned_in_outlined,
                    title: 'No staff assigned yet',
                    subtitle:
                        'Coordinators and volunteer handlers will appear here.',
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: assignments.length,
                  itemBuilder: (context, index) {
                    final ass = assignments[index];
                    final memberProfile =
                        ass['profiles'] as Map<String, dynamic>?;
                    final roleVal =
                        ass['assignment_role'] as String? ?? 'volunteer';
                    final assignmentRole = AssignmentRole.fromString(roleVal);

                    return ClayCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      borderRadius: 18,
                      child: Row(
                        children: [
                          UserAvatar(
                              name: memberProfile?['full_name'] ?? '?',
                              radius: 18),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  memberProfile?['full_name'] ??
                                      'Unknown Member',
                                  style: GoogleFonts.inter(
                                      color: context.palette.textPrimary,
                                      fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  assignmentRole.label,
                                  style: GoogleFonts.inter(
                                      color: context.palette.iosBlue,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          if (isAuthorized)
                            IconButton(
                              icon: Icon(Icons.remove_circle_outline,
                                  color: context.palette.redFg, size: 20),
                              onPressed: () => _removeAssignment(ass['id']),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                  child: Text('Error: $e',
                      style: const TextStyle(color: Colors.redAccent))),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddAssignmentDialog(List<ClubMember> members) {
    ClubMember? selectedMember;
    AssignmentRole selectedRole = AssignmentRole.volunteer;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: context.palette.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: context.palette.borderSoft)),
          title: Text(
            'Assign Event Staff',
            style: GoogleFonts.inter(
                color: context.palette.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              final p = context.palette;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Select Member',
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.borderSoft),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<ClubMember>(
                        value: selectedMember,
                        dropdownColor: p.card,
                        isExpanded: true,
                        hint: Text('Choose Member',
                            style: GoogleFonts.inter(color: p.textMuted)),
                        style: GoogleFonts.inter(color: p.textPrimary),
                        onChanged: (val) {
                          setDialogState(() {
                            selectedMember = val;
                          });
                        },
                        items: members.map((m) {
                          return DropdownMenuItem(
                            value: m,
                            child: Text(m.memberName ?? 'Unknown'),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Assign Role',
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.borderSoft),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<AssignmentRole>(
                        value: selectedRole,
                        dropdownColor: p.card,
                        isExpanded: true,
                        style: GoogleFonts.inter(color: p.textPrimary),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedRole = val;
                            });
                          }
                        },
                        items: AssignmentRole.values.map((r) {
                          return DropdownMenuItem(
                            value: r,
                            child: Text(r.label),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: context.palette.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (selectedMember == null) return;
                Navigator.pop(context);
                try {
                  final curUser = ref.read(currentProfileProvider);
                  await ref.read(schedulingControllerProvider).assignMember(
                        eventId: _focusedEvent!.id,
                        userId: selectedMember!.userId,
                        role: selectedRole,
                        assignedBy: curUser?.id ?? '',
                      );
                  AppToast.success(context, 'Staff assigned successfully');
                } catch (e) {
                  AppToast.error(context, 'Assignment failed: $e');
                }
              },
              child: const Text('Assign'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _removeAssignment(String assignmentId) async {
    try {
      await ref
          .read(schedulingControllerProvider)
          .removeAssignment(assignmentId, _focusedEvent!.id);
      AppToast.success(context, 'Assignment removed');
    } catch (e) {
      AppToast.error(context, 'Removal failed: $e');
    }
  }

  // ============================================================================
  // TAB 3: BRANCH CONSTRAINTS
  // ============================================================================
  Widget _buildConstraintsTab(List<Event> events) {
    final constraintsAsync =
        ref.watch(eventConstraintsProvider(_focusedEvent!.id));
    final List<String> branches = [
      'CSE',
      'ISE',
      'CI',
      'CB',
      'RI',
      'ECE',
      'VL',
      'EI',
      'EE',
      'CV',
      'ME'
    ];

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFocusedEventHeader(events),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Branch Participation Limits',
                style: GoogleFonts.inter(
                    color: context.palette.textSecondary, fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: () => _showAddConstraintDialog(branches),
                icon: Icon(Icons.add_moderator_rounded,
                    color: context.palette.greenFg, size: 16),
                label: Text('Add Rule',
                    style: GoogleFonts.inter(
                        color: context.palette.greenFg,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: constraintsAsync.when(
              data: (constraints) {
                if (constraints.isEmpty) {
                  return const EmptyView(
                    icon: Icons.rule_rounded,
                    title: 'No branch constraints set',
                    subtitle:
                        'Registrations are currently unrestricted by department limits.',
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: constraints.length,
                  itemBuilder: (context, index) {
                    final c = constraints[index];

                    return ClayCard(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      borderRadius: 18,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: context.palette.amberBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  c.branch,
                                  style: GoogleFonts.inter(
                                    color: context.palette.amberFg,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Text(
                                'Max Limit: ${c.maxParticipants}',
                                style: GoogleFonts.inter(
                                    color: context.palette.textPrimary,
                                    fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline_rounded,
                                color: context.palette.redFg),
                            onPressed: () => _deleteConstraint(c.id),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                  child: Text('Error: $e',
                      style: const TextStyle(color: Colors.redAccent))),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddConstraintDialog(List<String> branches) {
    String selectedBranch = branches.first;
    final limitCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: context.palette.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: context.palette.borderSoft)),
              title: Text(
                'Add Branch Limit',
                style: GoogleFonts.inter(
                    color: context.palette.textPrimary, fontWeight: FontWeight.w800),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Select Branch',
                      style: GoogleFonts.inter(color: context.palette.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: context.palette.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.palette.borderSoft),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedBranch,
                        dropdownColor: context.palette.card,
                        isExpanded: true,
                        style: GoogleFonts.inter(color: context.palette.textPrimary),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() {
                              selectedBranch = val;
                            });
                          }
                        },
                        items: branches
                            .map((b) =>
                                DropdownMenuItem(value: b, child: Text(b)))
                            .toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Maximum Participants limit',
                      style: GoogleFonts.inter(color: context.palette.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  ClayTextField(
                    controller: limitCtrl,
                    keyboardType: TextInputType.number,
                    hintText: 'e.g. 15',
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel',
                      style: GoogleFonts.inter(color: context.palette.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final limit = int.tryParse(limitCtrl.text);
                    if (limit == null || limit <= 0) return;
                    Navigator.pop(context);

                    try {
                      await ref
                          .read(schedulingControllerProvider)
                          .saveParticipationConstraint(
                            eventId: _focusedEvent!.id,
                            branch: selectedBranch,
                            maxParticipants: limit,
                          );
                      AppToast.success(context, 'Branch limit saved successfully');
                    } catch (e) {
                      AppToast.error(context, 'Failed to save rule: $e');
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteConstraint(String id) async {
    try {
      await ref
          .read(schedulingControllerProvider)
          .deleteParticipationConstraint(id, _focusedEvent!.id);
      AppToast.success(context, 'Branch limit deleted');
    } catch (e) {
      AppToast.error(context, 'Failed: $e');
    }
  }

  // ============================================================================
  // FOCUS HEADER
  // ============================================================================
  Widget _buildFocusedEventHeader(List<Event> events) {
    final p = context.palette;
    return ClayCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      borderRadius: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Managing Configurations For:',
                  style: GoogleFonts.inter(
                      color: p.textMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  _focusedEvent!.name,
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _showFocusedEventPicker(events),
            child: Text('Switch Event',
                style: GoogleFonts.inter(color: p.iosBlue, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showFocusedEventPicker(List<Event> events) {
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
          title: Text('Choose Focused Event',
              style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w700)),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: events.length,
              itemBuilder: (context, index) {
                final e = events[index];
                return ListTile(
                  onTap: () {
                    setState(() {
                      _focusedEvent = e;
                    });
                    Navigator.pop(context);
                  },
                  title:
                      Text(e.name, style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w600)),
                  subtitle: Text(e.category.label,
                      style:
                          GoogleFonts.inter(color: p.textMuted, fontSize: 11)),
                  trailing: _focusedEvent!.id == e.id
                      ? Icon(Icons.check_circle_rounded,
                          color: p.iosBlue)
                      : null,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

// Form sheet to capture details of schedules
class _ScheduleForm extends ConsumerStatefulWidget {
  final List<Event> events;
  final EventSchedule? schedule;

  const _ScheduleForm({required this.events, this.schedule});

  @override
  ConsumerState<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<_ScheduleForm> {
  final _formKey = GlobalKey<FormState>();

  late Event _selectedEvent;
  late DateTime _selectedDate;
  final _startTimeCtrl = TextEditingController();
  final _endTimeCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  bool _isParallel = false;
  final _parallelGroupCtrl = TextEditingController();
  final _volunteersCtrl = TextEditingController();
  ClubMember? _selectedCoordinator;
  final _notesCtrl = TextEditingController();

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    if (widget.schedule != null) {
      final s = widget.schedule!;
      _selectedEvent = widget.events.firstWhere((e) => e.id == s.eventId,
          orElse: () => widget.events.first);
      _selectedDate = s.scheduleDate;
      _startTimeCtrl.text = s.startTime.substring(0, 5);
      _endTimeCtrl.text = s.endTime.substring(0, 5);
      _venueCtrl.text = s.venue;
      _isParallel = s.isParallel;
      _parallelGroupCtrl.text = s.parallelGroup ?? '';
      _volunteersCtrl.text = s.volunteerCount.toString();
      _notesCtrl.text = s.notes ?? '';
    } else {
      _selectedEvent = widget.events.first;
      _selectedDate = DateTime.now();
      _startTimeCtrl.text = '09:00';
      _endTimeCtrl.text = '11:00';
      _volunteersCtrl.text = '0';
    }
  }

  @override
  void dispose() {
    _startTimeCtrl.dispose();
    _endTimeCtrl.dispose();
    _venueCtrl.dispose();
    _parallelGroupCtrl.dispose();
    _volunteersCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(memberListProvider);
    final p = context.palette;

    return Form(
      key: _formKey,
      child: ListView(
        shrinkWrap: true,
        children: [
          // Event
          Text('Event',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.borderSoft),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<Event>(
                value: _selectedEvent,
                dropdownColor: p.card,
                isExpanded: true,
                style: GoogleFonts.inter(color: p.textPrimary),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedEvent = val);
                },
                items: widget.events
                    .map((e) => DropdownMenuItem(value: e, child: Text(e.name)))
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Date Picker
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Date: ${DateFormat('yyyy-MM-dd').format(_selectedDate)}',
                style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w600),
              ),
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      _selectedDate = picked;
                    });
                  }
                },
                child: Text('Change Date',
                    style: GoogleFonts.inter(color: p.iosBlue, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Start & End Time
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Start Time',
                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _startTimeCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'HH:MM',
                        hintStyle: GoogleFonts.inter(color: p.textMuted),
                        filled: true,
                        fillColor: p.subtle,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('End Time',
                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _endTimeCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'HH:MM',
                        hintStyle: GoogleFonts.inter(color: p.textMuted),
                        filled: true,
                        fillColor: p.subtle,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Venue
          Text('Venue',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _venueCtrl,
            style: GoogleFonts.inter(color: p.textPrimary),
            decoration: InputDecoration(
              hintText: 'e.g. Auditorium, Seminar Hall',
              hintStyle: GoogleFonts.inter(color: p.textMuted),
              filled: true,
              fillColor: p.subtle,
            ),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter venue' : null,
          ),
          const SizedBox(height: 12),

          // Coordinator
          Text('Event Coordinator',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          membersAsync.when(
            data: (members) {
              // Try to resolve current selection
              if (widget.schedule?.coordinatorId != null &&
                  _selectedCoordinator == null) {
                _selectedCoordinator = members.firstWhere(
                  (m) => m.userId == widget.schedule!.coordinatorId,
                  orElse: () => members.first,
                );
              }
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.borderSoft),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<ClubMember?>(
                    value: _selectedCoordinator,
                    dropdownColor: p.card,
                    isExpanded: true,
                    hint: Text('Select coordinator (Optional)',
                        style: GoogleFonts.inter(color: p.textMuted)),
                    style: GoogleFonts.inter(color: p.textPrimary),
                    onChanged: (val) {
                      setState(() {
                        _selectedCoordinator = val;
                      });
                    },
                    items: [
                      const DropdownMenuItem(value: null, child: Text('None')),
                      ...members.map((m) => DropdownMenuItem(
                          value: m, child: Text(m.memberName ?? 'Unknown'))),
                    ],
                  ),
                ),
              );
            },
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox(),
          ),
          const SizedBox(height: 12),

          // Volunteer count
          Text('Required Volunteer Count',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _volunteersCtrl,
            keyboardType: TextInputType.number,
            style: GoogleFonts.inter(color: p.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: p.subtle,
            ),
          ),
          const SizedBox(height: 12),

          // Parallel Scheduling Toggle
          SwitchListTile(
            title: Text('Parallel Event Scheduling',
                style: GoogleFonts.inter(color: p.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text('Bypasses automated venue booking conflicts',
                style: GoogleFonts.inter(color: p.textMuted, fontSize: 11)),
            value: _isParallel,
            activeThumbColor: p.iosBlue,
            onChanged: (val) {
              setState(() {
                _isParallel = val;
              });
            },
            contentPadding: EdgeInsets.zero,
          ),
          if (_isParallel) ...[
            const SizedBox(height: 12),
            Text('Parallel Group Name',
                style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _parallelGroupCtrl,
              style: GoogleFonts.inter(color: p.textPrimary),
              decoration: InputDecoration(
                hintText: 'e.g. Group A',
                hintStyle: GoogleFonts.inter(color: p.textMuted),
                filled: true,
                fillColor: p.subtle,
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Notes
          Text('Scheduling Notes',
              style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _notesCtrl,
            style: GoogleFonts.inter(color: p.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: p.subtle,
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 20),

          // Save Button
          ClayButton(
            onPressed: _isSaving
                ? null
                : () async {
                    if (!_formKey.currentState!.validate()) return;
                    setState(() => _isSaving = true);

                    try {
                      final curUser = ref.read(currentProfileProvider);
                      final createdBy = curUser?.id ?? '';

                      await ref
                          .read(schedulingControllerProvider)
                          .saveEventSchedule(
                            id: widget.schedule?.id,
                            eventId: _selectedEvent.id,
                            scheduleDate: _selectedDate,
                            startTime: '${_startTimeCtrl.text}:00',
                            endTime: '${_endTimeCtrl.text}:00',
                            venue: _venueCtrl.text.trim(),
                            isParallel: _isParallel,
                            parallelGroup: _isParallel
                                ? _parallelGroupCtrl.text.trim()
                                : null,
                            volunteerCount:
                                int.tryParse(_volunteersCtrl.text) ?? 0,
                            coordinatorId: _selectedCoordinator?.userId,
                            notes: _notesCtrl.text.trim(),
                            createdBy: createdBy,
                          );

                      Navigator.pop(context);
                      AppToast.success(context, 'Schedule slot saved successfully');
                    } catch (e) {
                      setState(() => _isSaving = false);
                      String errMessage = e.toString();
                      if (errMessage.contains('Venue conflict detected')) {
                        _showConflictDialog(
                            errMessage.replaceAll('Exception: ', ''));
                      } else {
                        AppToast.error(context, 'Failed to save schedule: $e');
                      }
                    }
                  },
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save Slot'),
          ),
        ],
      ),
    );
  }

  void _showConflictDialog(String message) {
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: p.amberFg),
              const SizedBox(width: 8),
              Text('Venue Conflict', style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w700)),
            ],
          ),
          content: Text(
            message,
            style: GoogleFonts.inter(color: p.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Acknowledge',
                  style: GoogleFonts.inter(color: p.iosBlue, fontWeight: FontWeight.w600)),
            ),
          ],
        );
      },
    );
  }
}
