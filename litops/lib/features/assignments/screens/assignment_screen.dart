import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';

class AssignmentScreen extends ConsumerStatefulWidget {
  final Event? initialEvent;
  const AssignmentScreen({super.key, this.initialEvent});
  @override
  ConsumerState<AssignmentScreen> createState() => _AssignmentScreenState();
}

class _AssignmentScreenState extends ConsumerState<AssignmentScreen> {
  Event? _selectedEvent;
  List<Event> _events = [];
  List<EventAssignment> _assignments = [];
  List<Profile> _users = [];
  bool _loading = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final eventData = await SupabaseConfig.client
          .from(SupabaseTables.events)
          .select();
      final userData = await SupabaseConfig.client
          .from(SupabaseTables.profiles)
          .select()
          .eq('is_active', true);
      final list = (eventData as List).map((e) => Event.fromJson(e)).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() {
        _events = list;
        _users = (userData as List).map((u) => Profile.fromJson(u)).toList();
        if (widget.initialEvent != null) {
          _selectedEvent = _events.firstWhere(
            (e) => e.id == widget.initialEvent!.id,
            orElse: () => widget.initialEvent!,
          );
          _loadAssignments(_selectedEvent!.id);
        }
      });
    } catch (e) {
      debugPrint('Error loading assignments data: $e');
    }
  }

  Future<void> _loadAssignments(String eventId) async {
    setState(() => _loading = true);
    final data = await SupabaseConfig.client
        .from(SupabaseTables.eventAssignments)
        .select()
        .eq('event_id', eventId);
    setState(() {
      _assignments =
          (data as List).map((a) => EventAssignment.fromJson(a)).toList();
      _loading = false;
    });
  }

  Future<void> _assign(String userId, AssignmentRole role) async {
    if (_selectedEvent == null) return;
    final profile = ref.read(currentProfileProvider);
    try {
      await SupabaseConfig.client.from(SupabaseTables.eventAssignments).insert({
        'event_id': _selectedEvent!.id,
        'user_id': userId,
        'assignment_role': role.value,
        'assigned_by': profile!.id,
      });
      _loadAssignments(_selectedEvent!.id);
      if (mounted) {
        AppToast.success(
          context,
          'Crew assigned successfully',
          title: 'Crew Assigned',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.failed(
          context,
          'Error assigning crew: $e',
          title: 'Assignment Failed',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleConfig = ref.watch(roleConfigProvider);
    final isAuthorized = roleConfig.canAssignMembers;

    final filteredUsers = _users.where((u) {
      final query = _searchQuery.toLowerCase();
      return u.fullName.toLowerCase().contains(query) ||
          u.role.label.toLowerCase().contains(query);
    }).toList();

    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: const LitLifeAppBar(title: 'Event Assignments', showBack: true),
      body: Column(
        children: [
          // Select Event dropdown card
          Padding(
            padding: context.r.pageInsets,
            child: ClayCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select Event',
                    style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary),
                  ),
                  const SizedBox(height: 10),
                  ClayInsetCard(
                    borderRadius: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: DropdownButtonFormField<Event>(
                      initialValue: _selectedEvent,
                      dropdownColor: p.card,
                      decoration:
                          const InputDecoration(border: InputBorder.none),
                      items: _events
                          .map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e.name,
                                  style: GoogleFonts.inter(
                                      color: p.textPrimary, fontSize: 13))))
                          .toList(),
                      onChanged: (v) {
                        setState(() => _selectedEvent = v);
                        if (v != null) _loadAssignments(v.id);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_selectedEvent != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: ClayTextField(
                hintText: 'Search members...',
                prefixIcon: const Icon(Icons.search),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ),

          Expanded(
            child: _selectedEvent == null
                ? Center(
                    child: Text(
                        'Select an event to view and manage assignments.',
                        style:
                            GoogleFonts.inter(color: p.textSecondary)))
                : _loading
                    ? const LoadingView()
                    : filteredUsers.isEmpty
                        ? Center(
                            child: Text('No members found.',
                                style: GoogleFonts.inter(
                                    color: p.textSecondary)))
                        : ListView.builder(
                            padding: const EdgeInsets.only(
                                left: 16, right: 16, top: 8, bottom: 130),
                            itemCount: filteredUsers.length,
                            itemBuilder: (ctx, i) {
                              final user = filteredUsers[i];
                              final userAssignments = _assignments
                                  .where((a) => a.userId == user.id)
                                  .toList();

                              return ClayCard(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  mainAxisSize: MainAxisSize.max,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    UserAvatar(name: user.fullName),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            user.fullName,
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: p.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              StatusChip(
                                                label: user.role.label,
                                                color: p.iosBlue,
                                              ),
                                              if (userAssignments.isNotEmpty)
                                                StatusChip(
                                                  label: 'Assigned',
                                                  color: p.greenFg,
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isAuthorized)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: ClayButton(
                                          width: 90,
                                          height: 40,
                                          borderRadius: 12,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          isDanger: userAssignments.isNotEmpty,
                                          isGhost: userAssignments.isEmpty,
                                          onPressed: userAssignments.isNotEmpty
                                              ? () async {
                                                  for (final a
                                                      in userAssignments) {
                                                    await SupabaseConfig.client
                                                        .from(SupabaseTables
                                                            .eventAssignments)
                                                        .delete()
                                                        .eq('id', a.id);
                                                  }
                                                  _loadAssignments(
                                                      _selectedEvent!.id);
                                                }
                                              : () => _assign(user.id,
                                                  AssignmentRole.volunteer),
                                          child: Text(
                                            userAssignments.isNotEmpty
                                                ? 'Unassign'
                                                : 'Assign',
                                            style: GoogleFonts.inter(
                                              color: userAssignments.isNotEmpty
                                                  ? p.redFg
                                                  : p.iosBlue,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
