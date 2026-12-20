import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/utils/app_utils.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';

final eventsListProvider = StreamProvider<List<Event>>((ref) async* {
  Future<List<Event>?> fetchEvents() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.events)
          .select()
          .order('updated_at', ascending: false);
      return (res as List).map((e) => Event.fromJson(e)).toList();
    } catch (e) {
      debugPrint('⚠️ [Events] Auto-refresh fetch error: $e');
      return null;
    }
  }

  // 1. Initial immediate REST fetch
  final initial = await fetchEvents();
  yield initial ?? [];

  // 2. Continuous automatic refresh every 3 seconds
  await for (final _ in Stream.periodic(const Duration(seconds: 3))) {
    final fresh = await fetchEvents();
    if (fresh != null) {
      yield fresh;
    }
  }
});

final eventSearchQueryProvider = StateProvider<String>((ref) => '');
final eventCategoryFilterProvider = StateProvider<EventCategory?>((ref) => null);

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(eventsListProvider);
    final searchQuery = ref.watch(eventSearchQueryProvider);
    final categoryFilter = ref.watch(eventCategoryFilterProvider);

    final role = ref.watch(currentUserRoleProvider);
    final profile = ref.watch(currentProfileProvider);
    final r = context.r;

    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Events',
        showBack: Navigator.canPop(context),
        actions: [
          if (role.canManageEventSchedule || profile?.year == 4)
            CircleIconButton(
              icon: Icons.calendar_month_rounded,
              onTap: () => context.push('/scheduling'),
              tooltip: 'Schedule Events',
            ),
          SizedBox(width: context.r.w(6)),
          IosMoreButton(
            tooltip: 'Event Options',
            quickSegmentsBuilder: (ctx) => [
              if (role.canManageEvents)
                IosMenuQuickSegment(
                  icon: Icons.add_rounded,
                  tooltip: 'New Event',
                  onTap: () => context.push('/events/create'),
                ),
              if (role.canManageEventSchedule || profile?.year == 4)
                IosMenuQuickSegment(
                  icon: Icons.calendar_month_rounded,
                  tooltip: 'Schedule',
                  onTap: () => context.push('/scheduling'),
                ),
              IosMenuQuickSegment(
                icon: Icons.leaderboard_rounded,
                tooltip: 'Results',
                onTap: () => context.push('/leaderboard'),
              ),
            ],
            actionsBuilder: (ctx) => [
              if (role.canManageEvents)
                IosMenuAction(
                  label: 'Create Event',
                  subtitle: 'Add a new fest competition',
                  icon: Icons.add_circle_outline_rounded,
                  hasChevron: true,
                  onTap: () => context.push('/events/create'),
                ),
              IosMenuAction(
                label: 'Refresh Events',
                icon: Icons.refresh_rounded,
                onTap: () => ref.invalidate(eventsListProvider),
              ),
            ],
          ),
        ],
      ),
      body: eventsAsync.when(
        data: (events) {
          final filteredEvents = events.where((event) {
            final query = searchQuery.toLowerCase();
            final matchesSearch = event.name.toLowerCase().contains(query) ||
                (event.venue?.toLowerCase().contains(query) ?? false);
            final matchesCategory = categoryFilter == null || event.category == categoryFilter;
            return matchesSearch && matchesCategory;
          }).toList();

          // Apply Sorting Logic
          filteredEvents.sort((a, b) {
            // 1. Status Priority (Top/Active -> Future -> Bottom/Closed)
            int getStatusPriority(EventStatus status) {
              switch (status) {
                case EventStatus.ongoing:
                case EventStatus.registrationOpen:
                  return 0;
                case EventStatus.upcoming:
                  return 1;
                case EventStatus.draft:
                  return 2;
                case EventStatus.registrationClosed:
                case EventStatus.completed:
                case EventStatus.resultsPublished:
                case EventStatus.archived:
                  return 3;
              }
            }

            final pA = getStatusPriority(a.status);
            final pB = getStatusPriority(b.status);
            
            if (pA != pB) return pA.compareTo(pB);

            // 2. Category Priority (Balwaan -> Buddhimaan -> Darpan -> Kalakruthi)
            if (a.category.index != b.category.index) {
              return a.category.index.compareTo(b.category.index);
            }

            // 3. Recency (Newest first if same status and category)
            return b.createdAt.compareTo(a.createdAt);
          });

          return Column(
            children: [
              // Search and Category Filters
              Padding(
                padding: context.r.pageInsets,
                child: Column(
                  children: [
                    ClayTextField(
                      controller: _searchCtrl,
                      hintText: 'Search events...',
                      prefixIcon: const Icon(Icons.search),
                      onChanged: (val) {
                        ref.read(eventSearchQueryProvider.notifier).state = val.trim();
                      },
                      suffixIcon: searchQuery.isNotEmpty
                          ? GestureDetector(
                              child: const Icon(Icons.clear),
                              onTap: () {
                                _searchCtrl.clear();
                                ref.read(eventSearchQueryProvider.notifier).state = '';
                              },
                            )
                          : null,
                    ),
                    SizedBox(height: r.h(12)),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          CategoryChip(
                            category: 'All',
                            active: categoryFilter == null,
                            onTap: () {
                              ref.read(eventCategoryFilterProvider.notifier).state = null;
                            },
                          ),
                          ...EventCategory.values.map((cat) {
                            return Padding(
                              padding: EdgeInsets.only(left: r.w(8)),
                              child: CategoryChip(
                                category: cat.value,
                                active: categoryFilter == cat,
                                onTap: () {
                                  ref.read(eventCategoryFilterProvider.notifier).state = cat;
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filteredEvents.isEmpty
                    ? const EmptyView(
                        icon: Icons.event_busy_outlined,
                        title: 'No events found',
                        subtitle: 'Check the search term or category filter.',
                      )
                    : RefreshIndicator(
                        onRefresh: () async => ref.invalidate(eventsListProvider),
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                          cacheExtent: 600,
                          padding: EdgeInsets.only(
                            left: r.pagePadding,
                            right: r.pagePadding,
                            top: r.h(8),
                            bottom: r.listBottomPadding,
                          ),
                          itemCount: filteredEvents.length,
                          itemBuilder: (context, index) {
                            final event = filteredEvents[index];
                            return IosAppear(
                              index: index,
                              child: RepaintBoundary(
                                child: _buildEventCard(context, event),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
        loading: () => const LoadingView(),
        error: (err, _) => Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: r.w(24)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.wifi_off_rounded, size: r.icon(48), color: p.redFg),
                SizedBox(height: r.h(16)),
                Text(
                  'Unable to load events',
                  style: GoogleFonts.inter(
                    fontSize: r.sp(18),
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                SizedBox(height: r.h(8)),
                Text(
                  'Please check your internet connection and try again.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: r.sp(13),
                    color: p.textSecondary,
                  ),
                ),
                SizedBox(height: r.h(20)),
                ClayButton(
                  width: r.w(130),
                  height: r.h(42),
                  borderRadius: r.radius(21),
                  onPressed: () => ref.invalidate(eventsListProvider),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.refresh_rounded, size: r.icon(16), color: p.accentDarkFg),
                      SizedBox(width: r.w(6)),
                      Text(
                        'Retry',
                        style: GoogleFonts.inter(
                          color: p.accentDarkFg,
                          fontWeight: FontWeight.w700,
                          fontSize: r.sp(14),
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
      floatingActionButton: ref.watch(roleConfigProvider).canCreateEvents
          ? Padding(
              padding: EdgeInsets.only(bottom: r.h(120), right: r.w(8)),
              child: ClayButton(
                width: r.w(130),
                height: r.h(48),
                borderRadius: r.radius(24),
                onPressed: () => context.push('/events/create'),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: r.icon(16)),
                    SizedBox(width: r.w(6)),
                    const Text('New Event'),
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildEventCard(BuildContext context, Event event) {
    final r = context.r;
    final p = context.palette;
    return ClayCard(
      margin: EdgeInsets.only(bottom: r.h(14)),
      padding: EdgeInsets.all(r.w(14)),
      onTap: () => context.push('/events/${event.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category Icon Container
          Container(
            width: r.w(48),
            height: r.w(48),
            decoration: BoxDecoration(
              color: p.subtle,
              borderRadius: BorderRadius.circular(r.radius(14)),
              border: Border.all(color: p.borderSoft),
            ),
            alignment: Alignment.center,
            child: Icon(
              _getCategoryIcon(event.category),
              color: AppTheme.getCategoryColor(event.category.value),
              size: r.icon(22),
            ),
          ),
          SizedBox(width: r.w(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        event.name,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: r.sp(14.5),
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: r.w(8)),
                    StatusChip(label: event.status.label),
                  ],
                ),
                SizedBox(height: r.h(4)),
                Text(
                  event.description ?? 'No description provided.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(11.5)),
                ),
                SizedBox(height: r.h(8)),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: r.icon(12), color: p.textMuted),
                    SizedBox(width: r.w(4)),
                    Text(
                      event.venue ?? 'TBD',
                      style: GoogleFonts.inter(fontSize: r.sp(10.5), color: p.textMuted),
                    ),
                    SizedBox(width: r.w(12)),
                    Icon(Icons.calendar_today_outlined, size: r.icon(12), color: p.textMuted),
                    SizedBox(width: r.w(4)),
                    Text(
                      event.eventDate != null
                          ? AppUtils.formatDate(event.eventDate!)
                          : 'TBD',
                      style: GoogleFonts.inter(fontSize: r.sp(10.5), color: p.textMuted),
                    ),
                  ],
                ),
                EventConstraintBadges(eventId: event.id),
                if (event.status == EventStatus.registrationOpen) ...[
                  SizedBox(height: r.h(8)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      onTap: () => context.push('/registration', extra: event),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: r.w(10), vertical: r.h(5)),
                        decoration: BoxDecoration(
                          color: p.blueBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.iosBlue.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.qr_code_scanner_rounded, size: r.icon(14), color: p.blueFg),
                            SizedBox(width: r.w(5)),
                            Text(
                              'Scan QR / Register',
                              style: GoogleFonts.inter(
                                color: p.blueFg,
                                fontWeight: FontWeight.w700,
                                fontSize: r.sp(11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ] else if (event.status == EventStatus.completed || event.status == EventStatus.resultsPublished) ...[
                  SizedBox(height: r.h(8)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                      onTap: () => context.push('/results/score/${event.id}'),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: r.w(10), vertical: r.h(5)),
                        decoration: BoxDecoration(
                          color: event.status == EventStatus.resultsPublished
                              ? p.greenBg
                              : p.blueBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: event.status == EventStatus.resultsPublished
                                ? p.greenFg.withValues(alpha: 0.35)
                                : p.iosBlue.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.emoji_events_rounded,
                              size: r.icon(14),
                              color: event.status == EventStatus.resultsPublished ? p.greenFg : p.blueFg,
                            ),
                            SizedBox(width: r.w(5)),
                            Text(
                              event.status == EventStatus.resultsPublished ? 'Results Published' : 'Publish Results',
                              style: GoogleFonts.inter(
                                color: event.status == EventStatus.resultsPublished ? p.greenFg : p.blueFg,
                                fontWeight: FontWeight.w700,
                                fontSize: r.sp(11.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                  ),
                ] else if (event.status == EventStatus.ongoing) ...[
                  SizedBox(height: r.h(8)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: r.w(8), vertical: r.h(4)),
                      decoration: BoxDecoration(
                        color: p.greenBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: p.greenFg.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.play_circle_fill_rounded, size: r.icon(12), color: p.greenFg),
                          SizedBox(width: r.w(4)),
                          Text(
                            'Ongoing',
                            style: GoogleFonts.inter(
                              color: p.greenFg,
                              fontWeight: FontWeight.w700,
                              fontSize: r.sp(10.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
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
}

final eventConstraintsSummaryProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, eventId) async {
  try {
    final constraints = await SupabaseConfig.client
        .from(SupabaseTables.participationConstraints)
        .select()
        .eq('event_id', eventId);
        
    if ((constraints as List).isEmpty) return [];

    final regs = await SupabaseConfig.client
        .from(SupabaseTables.registrations)
        .select('student_master(branch)')
        .eq('event_id', eventId)
        .eq('is_cancelled', false);

    final counts = <String, int>{};
    for (final r in regs as List) {
      final student = r['student_master'] as Map<String, dynamic>?;
      if (student != null) {
        final branch = student['branch'] as String?;
        if (branch != null) {
          counts[branch] = (counts[branch] ?? 0) + 1;
        }
      }
    }

    return constraints.map((c) {
      final branch = c['branch'] as String;
      final maxVal = c['max_participants'] as int;
      final current = counts[branch] ?? 0;
      return {
        'branch': branch,
        'current': current,
        'max': maxVal,
      };
    }).toList();
  } catch (_) {
    return [];
  }
});

class EventConstraintBadges extends ConsumerWidget {
  final String eventId;
  const EventConstraintBadges({super.key, required this.eventId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = context.r;
    final summaryAsync = ref.watch(eventConstraintsSummaryProvider(eventId));
    return summaryAsync.when(
      data: (summary) {
        if (summary.isEmpty) return const SizedBox();
        return Padding(
          padding: EdgeInsets.only(top: r.h(8.0)),
          child: Wrap(
            spacing: r.w(6),
            runSpacing: r.h(4),
            children: summary.map((s) {
              final branch = s['branch'] as String;
              final current = s['current'] as int;
              final maxVal = s['max'] as int;
              final isFull = current >= maxVal;

              final p = context.palette;
              final badgeColor = isFull ? p.redFg : p.greenFg;
              final badgeBg = isFull ? p.redBg : p.greenBg;

              return Container(
                padding: EdgeInsets.symmetric(horizontal: r.w(8), vertical: r.h(3)),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(r.radius(20)),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  '$branch: $current/$maxVal',
                  style: GoogleFonts.inter(
                    fontSize: r.sp(9.5),
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
      loading: () => const SizedBox(),
      error: (_, __) => const SizedBox(),
    );
  }
}
