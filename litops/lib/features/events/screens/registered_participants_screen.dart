import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';

final registeredParticipantsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, eventId) async {
  final client = SupabaseConfig.client;
  
  // Fetch event first to know if it's a team event
  final eventResponse = await client
      .from(SupabaseTables.events)
      .select()
      .eq('id', eventId)
      .single();
  
  final event = Event.fromJson(eventResponse);
  
  // Rule-based check: isTeamEvent flag OR teamSize > 1
  final isTeamEvent = event.isTeamEvent || event.teamSize > 1;
  
  if (isTeamEvent) {
    // Fetch teams with captain details and member count
    final response = await client
        .from(SupabaseTables.teams)
        .select('*, captain:student_master!captain_id(*), team_members(count)')
        .eq('event_id', eventId)
        .order('created_at', ascending: false);
        
    return (response as List).map((t) => t as Map<String, dynamic>).toList();
  } else {
    // Fetch individual registrations with student details
    final response = await client
        .from(SupabaseTables.registrations)
        .select('*, student:student_master!student_id(*)')
        .eq('event_id', eventId)
        .eq('is_cancelled', false)
        .order('registered_at', ascending: false);
        
    return (response as List).map((r) => r as Map<String, dynamic>).toList();
  }
});

final eventProvider = FutureProvider.family<Event, String>((ref, eventId) async {
  final response = await SupabaseConfig.client
      .from(SupabaseTables.events)
      .select()
      .eq('id', eventId)
      .single();
  return Event.fromJson(response);
});

class RegisteredParticipantsScreen extends ConsumerWidget {
  final String eventId;
  final Event? event;
  const RegisteredParticipantsScreen({super.key, required this.eventId, this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final participantsAsync = ref.watch(registeredParticipantsProvider(eventId));
    final eventAsync = event != null 
        ? AsyncValue.data(event!) 
        : ref.watch(eventProvider(eventId));

    return eventAsync.when(
      data: (eventData) {
        final isTeamEvent = eventData.isTeamEvent || eventData.teamSize > 1;
        final p = context.palette;
        
        return Scaffold(
          backgroundColor: p.canvas,
          appBar: LitLifeAppBar(
            showBack: true,
            title: isTeamEvent ? 'Registered Teams' : 'Registered Participants',
          ),
          body: participantsAsync.when(
            data: (list) {
              if (list.isEmpty) {
                return EmptyView(
                  icon: isTeamEvent ? Icons.groups_outlined : Icons.person_outline_rounded,
                  title: isTeamEvent ? 'No Teams' : 'No Registrations',
                  subtitle: isTeamEvent 
                      ? 'No teams have registered for this event yet.'
                      : 'No participants have registered for this event yet.',
                );
              }

              return RefreshIndicator(
                onRefresh: () => ref.refresh(registeredParticipantsProvider(eventId).future),
                child: ListView.builder(
                  padding: context.r.pageInsets,
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final item = list[index];
                    if (isTeamEvent) {
                      return _buildTeamCard(context, item);
                    } else {
                      return _buildIndividualCard(context, item);
                    }
                  },
                ),
              );
            },
            loading: () => const LoadingView(),
            error: (e, s) => ErrorView(message: e.toString()),
          ),
        );
      },
      loading: () => Scaffold(
        backgroundColor: context.palette.canvas,
        body: const LoadingView(),
      ),
      error: (e, s) => Scaffold(
        backgroundColor: context.palette.canvas,
        body: ErrorView(message: e.toString()),
      ),
    );
  }

  Widget _buildTeamCard(BuildContext context, Map<String, dynamic> team) {
    final captain = team['captain'] != null ? Student.fromJson(team['captain']) : null;
    final membersData = team['team_members'] as List?;
    final memberCount = (membersData != null && membersData.isNotEmpty) 
        ? (membersData[0]['count'] ?? 0)
        : 0;
    final p = context.palette;

    return ClayCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  team['team_name'] ?? 'Unnamed Team',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              const StatusChip(label: 'Confirmed'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.person_outline, size: 14, color: p.textSecondary),
              const SizedBox(width: 8),
              Text(
                'Captain: ${captain?.name ?? 'Unknown'}',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.groups_outlined, size: 14, color: p.textSecondary),
              const SizedBox(width: 8),
              Text(
                'Members: $memberCount',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIndividualCard(BuildContext context, Map<String, dynamic> registration) {
    if (registration['student'] == null) {
      return const SizedBox();
    }
    
    final student = Student.fromJson(registration['student']);
    final year = student.year;
    final String friendlyYear = (year >= 1 && year <= 4) 
        ? ['First Year', 'Second Year', 'Third Year', 'Fourth Year'][year - 1]
        : 'Year $year';
    final p = context.palette;

    return ClayCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          UserAvatar(name: student.name, radius: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${student.branch} • $friendlyYear',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
                Text(
                  student.usn,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: p.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle, color: p.greenFg, size: 18),
        ],
      ),
    );
  }
}
