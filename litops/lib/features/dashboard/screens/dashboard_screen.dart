import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../admin/providers/admin_providers.dart';
import '../../admin/providers/visibility_settings_provider.dart';
import '../../../core/enums/enums.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/config/role_config.dart';
import '../../settings/screens/settings_screen.dart';
import 'package:intl/intl.dart';

final activeProfilesStreamProvider = StreamProvider<List<Profile>>((ref) async* {
  Future<List<Profile>> fetchProfiles() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.profiles)
          .select()
          .eq('is_active', true);
      final list = (res as List).map((json) => Profile.fromJson(json)).toList();
      list.sort((a, b) {
        final levelA = a.role.hierarchyLevel;
        final levelB = b.role.hierarchyLevel;
        if (levelA != levelB) {
          return levelA.compareTo(levelB);
        }
        return a.fullName.compareTo(b.fullName);
      });
      return list;
    } catch (_) {
      return [];
    }
  }

  yield await fetchProfiles();

  await for (final _ in Stream.periodic(const Duration(seconds: 4))) {
    yield await fetchProfiles();
  }
});

final rulebookStreamProvider = StreamProvider<Rulebook?>((ref) async* {
  Future<Rulebook?> fetchRulebook() async {
    try {
      final data = await SupabaseConfig.client
          .from('rulebook')
          .select()
          .maybeSingle();
      if (data != null) return Rulebook.fromJson(data);
    } catch (_) {}
    return null;
  }

  yield await fetchRulebook();

  await for (final _ in Stream.periodic(const Duration(seconds: 10))) {
    yield await fetchRulebook();
  }
});

final ongoingEventsProvider = StreamProvider<List<Event>>((ref) async* {
  Future<List<Event>> fetchOngoing() async {
    try {
      List<dynamic> data = [];
      try {
        data = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select()
            .inFilter('status', [
              EventStatus.ongoing.value,
              EventStatus.registrationOpen.value,
              'Ongoing',
              'Registration Open',
              'registration-open',
            ]);
      } catch (err) {
        debugPrint('⚠️ [Dashboard] ongoingEventsProvider inFilter error: $err');
      }

      if (data.isEmpty) {
        final allData = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select();
        data = (allData as List).where((row) {
          final s = (row['status'] as String? ?? '').toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
          return s == 'ongoing' || s == 'registration_open';
        }).toList();
      }

      final list = data.map((e) => Event.fromJson(e)).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    } catch (_) {
      return [];
    }
  }

  yield await fetchOngoing();
  await for (final _ in Stream.periodic(const Duration(seconds: 3))) {
    yield await fetchOngoing();
  }
});

final myAssignedEventsProvider = StreamProvider<List<Event>>((ref) async* {
  Future<List<Event>> fetchAssigned() async {
    try {
      final profile = ref.read(currentProfileProvider);
      if (profile == null) return [];
      
      final data = await SupabaseConfig.client
          .from(SupabaseTables.eventAssignments)
          .select('*, events!inner(*)')
          .eq('user_id', profile.id);
          
      return (data as List).map((e) => Event.fromJson(e['events'] as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  yield await fetchAssigned();

  await for (final _ in Stream.periodic(const Duration(seconds: 5))) {
    yield await fetchAssigned();
  }
});

final dashboardStatsProvider = StreamProvider<Map<String, int>>((ref) async* {
  Future<Map<String, int>> fetchStats() async {
    try {
      final membersRes = await SupabaseConfig.client.from(SupabaseTables.profiles).select('id').eq('is_active', true);
      final membersCount = (membersRes as List).length;

      final eventsRes = await SupabaseConfig.client.from(SupabaseTables.events).select('id');
      final registrationsRes = await SupabaseConfig.client.from(SupabaseTables.registrations).select('student_id').eq('is_cancelled', false);
      final attendanceRes = await SupabaseConfig.client.from(SupabaseTables.attendance).select('id');

      final events = (eventsRes as List).length;
      final uniqueRegisteredStudents = (registrationsRes as List).map((r) => r['student_id']).toSet().length;
      final att = (attendanceRes as List).length;

      return {
        'events': events,
        'registrations': uniqueRegisteredStudents > 0 ? uniqueRegisteredStudents : 0,
        'attendance': att,
        'students': membersCount,
      };
    } catch (e) {
      debugPrint('Error fetching dashboard stats: $e');
      return {
        'events': 0,
        'registrations': 0,
        'attendance': 0,
        'students': 0,
      };
    }
  }

  yield await fetchStats();

  await for (final _ in Stream.periodic(const Duration(seconds: 5))) {
    yield await fetchStats();
  }
});

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _timeGreeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  PreferredSizeWidget _buildAppBar(
      BuildContext context, WidgetRef ref, Profile? profile) {
    final p = context.palette;
    final r = context.r;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: r.h(58),
      titleSpacing: r.w(16),
      title: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: p.accentDark,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: r.w(8)),
          Flexible(
            child: Text(
              'THE LITERARY CLUB · MCE',
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: r.sp(11),
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                color: p.textPrimary,
              ),
            ),
          ),
        ],
      ),
      actions: [
        CircleIconButton(
          icon: Icons.search_rounded,
          size: 38,
          tooltip: 'Global Search',
          onTap: () => context.push('/search'),
        ),
        SizedBox(width: r.w(6)),
        CircleIconButton(
          icon: Icons.notifications_outlined,
          size: 38,
          tooltip: 'Notifications',
          onTap: () {
            final userId = SupabaseConfig.client.auth.currentUser?.id;
            if (userId != null) {
              showModalBottomSheet(
                context: context,
                useRootNavigator: true,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (ctx) => NotificationsSheet(userId: userId),
              );
            }
          },
        ),
        SizedBox(width: r.w(6)),
        IosMoreButton(
          size: 38,
          tooltip: 'Quick Actions',
          quickSegmentsBuilder: (ctx) => [
            IosMenuQuickSegment(
              icon: Icons.qr_code_scanner_rounded,
              tooltip: 'Scan',
              onTap: () => context.push('/scanner'),
            ),
            IosMenuQuickSegment(
              icon: Icons.event_note_rounded,
              tooltip: 'Events',
              onTap: () => context.go('/events'),
            ),
            IosMenuQuickSegment(
              icon: Icons.leaderboard_rounded,
              tooltip: 'Board',
              onTap: () => context.push('/leaderboard'),
            ),
          ],
          actionsBuilder: (ctx) => [
            IosMenuAction(
              label: 'Refresh Dashboard',
              subtitle: 'Sync latest fest activity',
              icon: Icons.refresh_rounded,
              onTap: () async {
                await ref.read(authStateProvider.notifier).refreshProfile();
                ref.invalidate(dashboardStatsProvider);
                ref.invalidate(ongoingEventsProvider);
              },
            ),
            IosMenuAction(
              label: 'Analytics',
              icon: Icons.insights_rounded,
              hasChevron: true,
              onTap: () => context.push('/analytics'),
            ),
            IosMenuAction(
              label: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              icon: isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              onTap: () => ref.read(themeModeProvider.notifier).toggle(),
            ),
            IosMenuAction(
              label: 'Settings',
              icon: Icons.settings_outlined,
              hasChevron: true,
              onTap: () => context.push('/settings'),
            ),
          ],
        ),
        SizedBox(width: r.w(6)),
        GestureDetector(
          onTap: () => context.go('/profile'),
          child: UserAvatar(
            name: profile?.fullName ?? 'U',
            imageUrl: profile?.photoUrl,
            radius: 17,
          ),
        ),
        SizedBox(width: r.w(16)),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: p.borderSoft),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final roleConfig = ref.watch(roleConfigProvider);
    final profile = roleConfig.profile;
    final statsAsync = ref.watch(dashboardStatsProvider);
    final ongoingAsync = ref.watch(ongoingEventsProvider);

    if (profile != null && !roleConfig.isCoreAdmin) {
      return _buildNonAdminDashboard(context, roleConfig, ref);
    }

    final visibility = ref.watch(yearVisibilityProvider(roleConfig.year));
    final bool isSuperAdmin = roleConfig.isSuperAdmin;
    final bool showStats = isSuperAdmin || visibility.showStatsStrip;
    final bool showServices = isSuperAdmin || visibility.showQuickServices;
    final bool showOngoing = isSuperAdmin || visibility.showOngoingEvents;
    final bool showRulebook = isSuperAdmin || visibility.showRulebook;
    final bool showStandings = isSuperAdmin || visibility.showLiveStandings;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: _buildAppBar(context, ref, profile),
      body: RefreshIndicator(
        color: p.accentDark,
        onRefresh: () async {
          await ref.read(authStateProvider.notifier).refreshProfile();
          ref.invalidate(visibilitySettingsRowsProvider);
          ref.invalidate(dashboardStatsProvider);
          ref.invalidate(ongoingEventsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: context.r.pageInsets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IosAppear(
                index: 0,
                child: _buildHeader(context, profile, roleConfig),
              ),
              if (roleConfig.showAdminConsole) ...[
                SizedBox(height: context.r.h(16)),
                IosAppear(
                  index: 1,
                  child: _buildAdminConsoleCard(context),
                ),
              ],
              if (showStats) ...[
                SizedBox(height: context.r.h(16)),
                IosAppear(
                  index: 2,
                  child: _buildBentoGrid(context, statsAsync, ongoingAsync),
                ),
              ],
              if (showServices) ...[
                SizedBox(height: context.r.h(22)),
                _buildSectionHeader(
                  context,
                  'Quick Services',
                  actionLabel: 'Analytics →',
                  onAction: () => context.push('/analytics'),
                ),
                SizedBox(height: context.r.h(10)),
                IosAppear(
                  index: 3,
                  child: _buildServicesGrid(context, roleConfig, ref),
                ),
              ],
              if (showOngoing) ...[
                SizedBox(height: context.r.h(22)),
                _buildSectionHeader(
                  context,
                  'Live & Open Events',
                  actionLabel: 'See all',
                  onAction: () => context.go('/events'),
                ),
                SizedBox(height: context.r.h(10)),
                ongoingAsync.when(
                  data: (events) {
                    if (events.isEmpty) {
                      return _buildEmptyState(
                        context,
                        'No events currently active or open for registration.',
                      );
                    }
                    return Column(
                      children: events
                          .map((e) => _buildEventCard(context, e, e.status == EventStatus.ongoing))
                          .toList(),
                    );
                  },
                  loading: () => Center(
                    child: Padding(
                      padding: EdgeInsets.all(context.r.w(16)),
                      child: CircularProgressIndicator(color: p.accentDark, strokeWidth: 2),
                    ),
                  ),
                  error: (e, _) => Text(
                    'Error: $e',
                    style: GoogleFonts.inter(color: p.redFg, fontSize: context.r.sp(13)),
                  ),
                ),
              ],
              SizedBox(height: context.r.h(22)),
              if (roleConfig.showRulebookCard && showRulebook) ...[
                IosAppear(
                  index: 5,
                  child: _buildRulebookCard(context, ref.watch(rulebookStreamProvider)),
                ),
              ] else if (!roleConfig.showRulebookCard && showStandings) ...[
                const IosAppear(
                  index: 5,
                  child: LiveRankingsWidget(),
                ),
              ],
              SizedBox(height: context.r.listBottomPadding),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNonAdminDashboard(
      BuildContext context, RoleConfig roleConfig, WidgetRef ref) {
    final p = context.palette;
    final profile = roleConfig.profile!;
    final ongoingAsync = ref.watch(ongoingEventsProvider);
    final assignedAsync = ref.watch(myAssignedEventsProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final visibility = ref.watch(yearVisibilityProvider(roleConfig.year));
    final r = context.r;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: _buildAppBar(context, ref, profile),
      body: RefreshIndicator(
        color: p.accentDark,
        onRefresh: () async {
          await ref.read(authStateProvider.notifier).refreshProfile();
          ref.invalidate(visibilitySettingsRowsProvider);
          ref.invalidate(ongoingEventsProvider);
          ref.invalidate(myAssignedEventsProvider);
          ref.invalidate(dashboardStatsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: r.pageInsets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(context, profile, roleConfig),
              if (!roleConfig.isJunior && visibility.showStatsStrip) ...[
                SizedBox(height: r.h(16)),
                _buildBentoGrid(context, statsAsync, ongoingAsync),
              ],
              if (visibility.showOngoingEvents) ...[
                SizedBox(height: r.h(22)),
                _buildSectionHeader(
                  context,
                  'Live & Open Events',
                  actionLabel: 'See all',
                  onAction: () => context.go('/events'),
                ),
                SizedBox(height: r.h(10)),
                ongoingAsync.when(
                  data: (events) {
                    if (events.isEmpty) {
                      return _buildEmptyState(
                        context,
                        'No events currently active or open for registration.',
                      );
                    }
                    return Column(
                      children: events
                          .map((e) => _buildEventCard(context, e, e.status == EventStatus.ongoing))
                          .toList(),
                    );
                  },
                  loading: () => Center(
                    child: Padding(
                      padding: EdgeInsets.all(r.w(16)),
                      child: CircularProgressIndicator(color: p.accentDark, strokeWidth: 2),
                    ),
                  ),
                  error: (e, _) => Text(
                    'Error: $e',
                    style: GoogleFonts.inter(color: p.redFg, fontSize: r.sp(13)),
                  ),
                ),
              ],
              if (roleConfig.showMyAssignedEvents && visibility.showAssignedEvents) ...[
                SizedBox(height: r.h(22)),
                _buildSectionHeader(context, 'My Assigned Events'),
                SizedBox(height: r.h(10)),
                assignedAsync.when(
                  data: (events) {
                    if (events.isEmpty) {
                      return _buildEmptyState(context, 'You have no upcoming assignments.');
                    }
                    return Column(
                      children: events.map((e) => _buildEventCard(context, e, false)).toList(),
                    );
                  },
                  loading: () => Center(
                    child: Padding(
                      padding: EdgeInsets.all(r.w(16)),
                      child: CircularProgressIndicator(color: p.accentDark, strokeWidth: 2),
                    ),
                  ),
                  error: (e, _) => Text(
                    'Error: $e',
                    style: GoogleFonts.inter(color: p.redFg, fontSize: r.sp(13)),
                  ),
                ),
              ],
              if (visibility.showQuickServices) ...[
                SizedBox(height: r.h(22)),
                _buildSectionHeader(context, 'Quick Services'),
                SizedBox(height: r.h(10)),
                _buildNonAdminServicesGrid(context, roleConfig, ref),
              ],
              SizedBox(height: r.h(22)),
              if (roleConfig.showRulebookCard && visibility.showRulebook) ...[
                IosAppear(
                  index: 4,
                  child: _buildRulebookCard(context, ref.watch(rulebookStreamProvider)),
                ),
              ] else if (!roleConfig.showRulebookCard && visibility.showLiveStandings) ...[
                const IosAppear(
                  index: 4,
                  child: LiveRankingsWidget(),
                ),
              ],
              SizedBox(height: r.listBottomPadding),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, String message) {
    final p = context.palette;
    final r = context.r;
    return ClayInsetCard(
      width: double.infinity,
      padding: EdgeInsets.all(r.w(18)),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(12.5)),
        ),
      ),
    );
  }

  Widget _buildEventCard(BuildContext context, Event event, bool isOngoing) {
    final p = context.palette;
    final r = context.r;
    final isRegOpen = event.status == EventStatus.registrationOpen;
    final isOngoingEvent = isOngoing || event.status == EventStatus.ongoing;

    String statusLabel;
    Color statusColor;
    if (isOngoingEvent) {
      statusLabel = 'Ongoing';
      statusColor = p.greenFg;
    } else if (isRegOpen) {
      statusLabel = 'Registration Open';
      statusColor = p.blueFg;
    } else if (event.status == EventStatus.resultsPublished) {
      statusLabel = 'Published';
      statusColor = p.greenFg;
    } else if (event.status == EventStatus.completed) {
      statusLabel = 'Completed';
      statusColor = p.textSecondary;
    } else if (event.status == EventStatus.registrationClosed) {
      statusLabel = 'Closed';
      statusColor = p.amberFg;
    } else {
      statusLabel = event.status.label;
      statusColor = p.amberFg;
    }

    return ClayCard(
      margin: EdgeInsets.only(bottom: r.h(10)),
      padding: EdgeInsets.all(r.w(14)),
      onTap: () => context.push('/events/${event.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  event.name,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: r.sp(13.5),
                    letterSpacing: -0.25,
                    color: p.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: r.w(8)),
              StatusChip(label: statusLabel, color: statusColor),
            ],
          ),
          SizedBox(height: r.h(6)),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: r.icon(13), color: p.textSecondary),
              SizedBox(width: r.w(4)),
              Expanded(
                child: Text(
                  '${event.venue ?? 'Venue TBD'} · ${event.eventDate != null ? DateFormat('MMM d').format(event.eventDate!) : 'Date TBD'}',
                  style: GoogleFonts.inter(
                    fontSize: r.sp(11.5),
                    color: p.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isRegOpen)
                GestureDetector(
                  onTap: () => context.push('/registration', extra: event),
                  child: Text(
                    'Register →',
                    style: GoogleFonts.inter(
                      color: p.iosBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: r.sp(11.5),
                    ),
                  ),
                )
              else if (event.status == EventStatus.completed)
                GestureDetector(
                  onTap: () => context.push('/results/score/${event.id}'),
                  child: Text(
                    'Score →',
                    style: GoogleFonts.inter(
                      color: p.iosBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: r.sp(11.5),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNonAdminServicesGrid(
      BuildContext context, RoleConfig roleConfig, WidgetRef ref) {
    final visibility = ref.watch(yearVisibilityProvider(roleConfig.year));
    final services = roleConfig
        .getQuickServices()
        .where((s) => visibility.isServiceVisible(s['route'] as String))
        .toList();
    if (services.isEmpty) return const SizedBox.shrink();
    final r = context.r;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: r.gridColumns(small: 3, medium: 4, large: 4),
        crossAxisSpacing: r.w(8),
        mainAxisSpacing: r.h(8),
        childAspectRatio: 0.96,
      ),
      itemCount: services.length,
      itemBuilder: (context, index) => _buildServiceCard(context, services[index]),
    );
  }

  Widget _buildHeader(
      BuildContext context, Profile? profile, RoleConfig roleConfig) {
    final p = context.palette;
    final r = context.r;
    final firstName = profile?.fullName.trim().split(' ').first;
    final displayName =
        (firstName == null || firstName.isEmpty) ? 'Member' : firstName;

    return Padding(
      padding: EdgeInsets.only(top: r.h(4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'WELCOME BACK',
                style: GoogleFonts.inter(
                  fontSize: r.sp(11),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: p.textMuted,
                ),
              ),
              SizedBox(width: r.w(8)),
              StatusChip(
                label: profile?.role.label ?? 'Crew',
                color: roleConfig.isCoreAdmin ? p.blueFg : p.textSecondary,
              ),
            ],
          ),
          SizedBox(height: r.h(4)),
          Text(
            '${_timeGreeting()}, $displayName!',
            style: GoogleFonts.inter(
              fontSize: r.sp(22),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              color: p.textPrimary,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBentoGrid(
    BuildContext context,
    AsyncValue<Map<String, int>> statsAsync,
    AsyncValue<List<Event>> ongoingAsync,
  ) {
    final p = context.palette;
    final r = context.r;
    final stats = statsAsync.value;
    if (stats == null && statsAsync.isLoading) {
      return SizedBox(
        height: r.h(80),
        child: Center(
          child: CircularProgressIndicator(color: p.accentDark, strokeWidth: 2),
        ),
      );
    }

    final studentsCount = stats?['students'] ?? 0;
    final activeEventsCount =
        ongoingAsync.value?.length ?? (stats?['events'] ?? 0);
    final regCount = stats?['registrations'] ?? 0;
    final attCount = stats?['attendance'] ?? 0;
    final attendanceRate =
        regCount > 0 ? (attCount / regCount * 100).clamp(0, 100).toStringAsFixed(0) : '0';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Club Members',
                value: NumberFormat('#,###').format(studentsCount),
                subtitle: 'Active roster',
                color: p.greenFg,
                icon: Icons.people_outline_rounded,
                onTap: () => context.push('/students'),
              ),
            ),
            SizedBox(width: r.w(10)),
            Expanded(
              child: StatCard(
                title: 'Active Events',
                value: '$activeEventsCount',
                subtitle: 'Live & open now',
                color: p.blueFg,
                icon: Icons.event_available_rounded,
                onTap: () => context.go('/events'),
              ),
            ),
          ],
        ),
        SizedBox(height: r.h(10)),
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Registrations',
                value: NumberFormat('#,###').format(regCount),
                subtitle: 'Across ${stats?['events'] ?? 0} events',
                color: p.textMuted,
                icon: Icons.confirmation_number_outlined,
                onTap: () => context.push('/registration'),
              ),
            ),
            SizedBox(width: r.w(10)),
            Expanded(
              child: StatCard(
                title: 'Attendance Rate',
                value: '$attendanceRate%',
                subtitle: '$attCount QR verified',
                color: p.greenFg,
                icon: Icons.qr_code_scanner_rounded,
                onTap: () => context.push('/attendance'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final p = context.palette;
    final r = context.r;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: r.sp(14),
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: p.textPrimary,
          ),
        ),
        if (actionLabel != null && onAction != null)
          IosPillButton(
            label: actionLabel,
            onTap: onAction,
            icon: Icons.chevron_right_rounded,
          ),
      ],
    );
  }

  Widget _buildServicesGrid(
      BuildContext context, RoleConfig roleConfig, WidgetRef ref) {
    final visibility = ref.watch(yearVisibilityProvider(roleConfig.year));
    final services = roleConfig.isSuperAdmin
        ? roleConfig.getQuickServices()
        : roleConfig
            .getQuickServices()
            .where((s) => visibility.isServiceVisible(s['route'] as String))
            .toList();
    if (services.isEmpty) return const SizedBox.shrink();
    final r = context.r;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: r.gridColumns(small: 3, medium: 4, large: 4),
        crossAxisSpacing: r.w(8),
        mainAxisSpacing: r.h(8),
        childAspectRatio: 0.96,
      ),
      itemCount: services.length,
      itemBuilder: (context, index) => _buildServiceCard(context, services[index]),
    );
  }

  Widget _buildServiceCard(BuildContext context, Map<String, dynamic> service) {
    final p = context.palette;
    final r = context.r;
    return ClayCard(
      padding: EdgeInsets.symmetric(horizontal: r.w(6), vertical: r.h(10)),
      borderRadius: 18,
      onTap: () {
        final route = service['route'] as String;
        const tabRoutes = ['/dashboard', '/events', '/admin', '/leaderboard', '/profile'];
        if (tabRoutes.contains(route)) {
          context.go(route);
        } else {
          context.push(route);
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: r.w(36),
            height: r.w(36),
            decoration: BoxDecoration(
              color: ((service['color'] as Color?) ?? p.iosBlue)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(
              service['icon'] as IconData,
              color: (service['color'] as Color?) ?? p.iosBlue,
              size: r.icon(19),
            ),
          ),
          SizedBox(height: r.h(6)),
          Text(
            service['label'] as String,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: r.sp(10.5),
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  /// Prototype's signature `.pill-dark` Enterprise Admin Console banner card.
  Widget _buildAdminConsoleCard(BuildContext context) {
    final p = context.palette;
    final r = context.r;
    return GestureDetector(
      onTap: () => context.push('/admin'),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(r.w(16)),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E293B), Color(0xFF334155)],
          ),
          borderRadius: BorderRadius.circular(LitOpsTokens.cardRadius),
          boxShadow: p.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: r.w(40),
              height: r.w(40),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.verified_user_rounded,
                color: const Color(0xFFA5B4FC),
                size: r.icon(20),
              ),
            ),
            SizedBox(width: r.w(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Enterprise Admin Console',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: r.sp(13.5),
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                    ),
                  ),
                  SizedBox(height: r.h(2)),
                  Text(
                    'Manage members, points, audit & auth control',
                    style: GoogleFonts.inter(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: r.sp(11),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white.withValues(alpha: 0.8),
              size: r.icon(20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRulebookCard(
      BuildContext context, AsyncValue<Rulebook?> rulebookAsync) {
    final p = context.palette;
    final r = context.r;
    return rulebookAsync.when(
      data: (rulebook) {
        if (rulebook == null) {
          return ClayCard(
            width: double.infinity,
            padding: EdgeInsets.all(r.w(16)),
            child: Row(
              children: [
                Icon(Icons.picture_as_pdf_outlined,
                    color: p.textMuted, size: r.icon(22)),
                SizedBox(width: r.w(12)),
                Expanded(
                  child: Text(
                    'Rulebook not available.',
                    style: GoogleFonts.inter(
                      color: p.textSecondary,
                      fontSize: r.sp(12.5),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return ClayCard(
          width: double.infinity,
          padding: EdgeInsets.all(r.w(16)),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(r.w(10)),
                decoration: BoxDecoration(
                  color: p.blueBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.picture_as_pdf_rounded,
                    color: p.blueFg, size: r.icon(20)),
              ),
              SizedBox(width: r.w(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fest Rulebook',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: r.sp(14),
                        letterSpacing: -0.25,
                        color: p.textPrimary,
                      ),
                    ),
                    SizedBox(height: r.h(2)),
                    Text(
                      'Updated ${DateFormat('MMM dd, yyyy').format(rulebook.uploadedAt)}',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(11.5),
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              ClayButton(
                onPressed: () =>
                    context.push('/rulebook/view', extra: rulebook.fileUrl),
                padding:
                    EdgeInsets.symmetric(horizontal: r.w(14), vertical: r.h(8)),
                child: const Text('Open'),
              ),
            ],
          ),
        );
      },
      loading: () => _buildLoadingCard(context),
      error: (e, _) => ClayCard(
        width: double.infinity,
        padding: EdgeInsets.all(r.w(16)),
        child: Text('Error loading rulebook: $e',
            style: GoogleFonts.inter(color: p.redFg, fontSize: r.sp(12))),
      ),
    );
  }

  Widget _buildLoadingCard(BuildContext context) {
    final p = context.palette;
    final r = context.r;
    return ClayCard(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: r.h(24)),
      child: Center(
        child: SizedBox(
          height: r.w(20),
          width: r.w(20),
          child: CircularProgressIndicator(strokeWidth: 2, color: p.accentDark),
        ),
      ),
    );
  }
}

class LiveRankingsWidget extends ConsumerWidget {
  const LiveRankingsWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final rankingsAsync = ref.watch(departmentRankingsProvider);
    final r = context.r;

    return ClayCard(
      width: double.infinity,
      padding: EdgeInsets.all(r.w(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: r.w(34),
                    height: r.w(34),
                    decoration: BoxDecoration(
                      color: p.amberBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.emoji_events_rounded,
                        color: p.amberFg, size: r.icon(17)),
                  ),
                  SizedBox(width: r.w(10)),
                  Text(
                    'Live Branch Standings',
                    style: GoogleFonts.inter(
                      fontSize: r.sp(14),
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => context.go('/leaderboard'),
                child: Icon(Icons.chevron_right_rounded,
                    color: p.textMuted, size: r.icon(20)),
              ),
            ],
          ),
          SizedBox(height: r.h(14)),
          rankingsAsync.when(
            skipLoadingOnReload: true,
            skipLoadingOnRefresh: true,
            data: (rankings) {
              if (rankings.isEmpty) {
                return Text(
                  'No standings available for the current fest.',
                  style: GoogleFonts.inter(
                      color: p.textSecondary, fontSize: r.sp(11.5)),
                );
              }

              final allRankings = rankings;
              final maxPoints =
                  allRankings.isNotEmpty ? allRankings.first.totalPoints : 1;

              return Column(
                children: [
                  SizedBox(
                    height: r.h(148),
                    child: BarChart(
                      BarChartData(
                        alignment: BarChartAlignment.spaceAround,
                        maxY: (maxPoints > 0 ? maxPoints : 10) * 1.2,
                        barTouchData: BarTouchData(enabled: false),
                        titlesData: FlTitlesData(
                          show: true,
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final index = value.toInt();
                                if (index < 0 ||
                                    index >= allRankings.take(8).length) {
                                  return const SizedBox.shrink();
                                }
                                final b = AppUtils.mapUsnBranchToOfficial(
                                    allRankings[index].branch);
                                return Padding(
                                  padding: EdgeInsets.only(top: r.h(6.0)),
                                  child: Text(
                                    b,
                                    style: GoogleFonts.inter(
                                      color: index == 0
                                          ? p.textPrimary
                                          : p.textMuted,
                                      fontSize: r.sp(9),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              },
                              reservedSize: r.h(26),
                            ),
                          ),
                          leftTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        gridData: const FlGridData(show: false),
                        borderData: FlBorderData(show: false),
                        barGroups: List.generate(allRankings.take(8).length,
                            (index) {
                          return BarChartGroupData(
                            x: index,
                            barRods: [
                              BarChartRodData(
                                toY: allRankings[index].totalPoints.toDouble(),
                                color: index == 0 ? p.iosBlue : p.strip,
                                width: r.w(14),
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(r.radius(8))),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                  SizedBox(height: r.h(16)),
                  ...List.generate(allRankings.length, (index) {
                    final rank = allRankings[index];
                    final isTop3 = index < 3;
                    final progress =
                        rank.totalPoints / (maxPoints > 0 ? maxPoints : 1);

                    return Container(
                      padding: EdgeInsets.symmetric(vertical: r.h(8.0)),
                      decoration: BoxDecoration(
                        border: index == allRankings.length - 1
                            ? null
                            : Border(bottom: BorderSide(color: p.borderSoft)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${index + 1} · ${AppUtils.mapUsnBranchToOfficial(rank.branch)}',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  fontSize: r.sp(12),
                                  color: p.textPrimary,
                                ),
                              ),
                              Text(
                                '${rank.totalPoints} pts',
                                style: GoogleFonts.inter(
                                  fontSize: r.sp(12),
                                  fontWeight: FontWeight.w700,
                                  color: isTop3 ? p.iosBlue : p.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: r.h(6)),
                          ClayProgressBar(progress: progress),
                        ],
                      ),
                    );
                  }),
                ],
              );
            },
            loading: () => Center(
              child: SizedBox(
                height: r.w(20),
                width: r.w(20),
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: p.accentDark),
              ),
            ),
            error: (e, _) => Text('Failed to load standings',
                style: GoogleFonts.inter(color: p.redFg, fontSize: r.sp(11))),
          ),
        ],
      ),
    );
  }
}
