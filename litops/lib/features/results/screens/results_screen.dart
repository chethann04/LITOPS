import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/app_utils.dart';

final completedEventsProvider = StreamProvider<List<Event>>((ref) async* {
  Future<List<Event>> fetchCompleted() async {
    try {
      final res = await SupabaseConfig.client
          .from(SupabaseTables.events)
          .select()
          .inFilter('status', [EventStatus.completed.value, EventStatus.resultsPublished.value])
          .order('updated_at', ascending: false);
      return (res as List).map((e) => Event.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  yield await fetchCompleted();

  await for (final _ in Stream.periodic(const Duration(seconds: 4))) {
    yield await fetchCompleted();
  }
});

final eventResultsProvider = StreamProvider.family<List<Map<String, dynamic>>, String>((ref, eventId) {
  return SupabaseConfig.client
      .from(SupabaseTables.results)
      .stream(primaryKey: ['id'])
      .eq('event_id', eventId)
      .handleError((e) => debugPrint('eventResults stream error: $e'))
      .map((data) {
        return List<Map<String, dynamic>>.from(data);
      });
});

final eventResultsWithDetailsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, eventId) async {
  ref.watch(eventResultsProvider(eventId));
  
  // Fetch the results with related data
  final data = await SupabaseConfig.client
      .from(SupabaseTables.results)
      .select('position, score, remarks, registrations!inner(student_master(id, name, usn, branch)), teams(id, team_name)')
      .eq('event_id', eventId);
  
  return List<Map<String, dynamic>>.from(data as List);
});

class ResultsScreen extends ConsumerStatefulWidget {
  const ResultsScreen({super.key});
  @override
  ConsumerState<ResultsScreen> createState() => _ResultsScreenState();
}

class _AnimatedTrophyIcon extends StatefulWidget {
  final bool isPublished;

  const _AnimatedTrophyIcon({required this.isPublished});

  @override
  State<_AnimatedTrophyIcon> createState() => _AnimatedTrophyIconState();
}

class _AnimatedTrophyIconState extends State<_AnimatedTrophyIcon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _translateAnimation;
  late Animation<Color?> _colorAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _translateAnimation = Tween<double>(begin: 0, end: 20).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _colorAnimation = ColorTween(begin: LitColors.ash, end: LitColors.amber).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    if (widget.isPublished) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(_AnimatedTrophyIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPublished != oldWidget.isPublished) {
      if (widget.isPublished) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.r;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _translateAnimation.value),
          child: Icon(
            Icons.emoji_events,
            color: _colorAnimation.value,
            size: r.icon(20),
          ),
        );
      },
    );
  }
}

class _ResultsScreenState extends ConsumerState<ResultsScreen> {
  final bool _loadingStandings = false;

  void _showResultsStandingsSheet(Event event) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ResultsStandingsSheet(event: event);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(completedEventsProvider);
    final r = context.r;
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: const LitLifeAppBar(title: 'Results & Standings', showBack: true),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: r.pagePadding,
          right: r.pagePadding,
          top: r.h(16),
          bottom: r.listBottomPadding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            eventsAsync.when(
              data: (events) => events.isEmpty
                  ? const EmptyView(icon: Icons.emoji_events_outlined, title: 'No events with results')
                  : Column(
                      children: events.asMap().entries.map((entry) {
                        final e = entry.value;
                        final isPublished = e.status == EventStatus.resultsPublished;
                        return ClayCard(
                          margin: EdgeInsets.only(bottom: r.h(12)),
                          padding: EdgeInsets.all(r.w(14)),
                          borderColor: isPublished ? p.greenFg.withValues(alpha: 0.35) : null,
                          onTap: () {
                            _showResultsStandingsSheet(e);
                          },
                          child: Row(
                            children: [
                              Container(
                                width: r.w(44),
                                height: r.w(44),
                                decoration: BoxDecoration(
                                  color: p.subtle,
                                  borderRadius: BorderRadius.circular(r.radius(12)),
                                ),
                                alignment: Alignment.center,
                                child: _AnimatedTrophyIcon(isPublished: isPublished),
                              ),
                              SizedBox(width: r.w(14)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.name,
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w700,
                                        fontSize: r.sp(14.5),
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: r.h(4)),
                                    Text(
                                      '${e.category.label} • ${isPublished ? "Results Published" : "Pending Scoring"}',
                                      style: GoogleFonts.inter(
                                        color: isPublished ? p.greenFg : p.textSecondary,
                                        fontSize: r.sp(11.5),
                                        fontWeight: isPublished ? FontWeight.w700 : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: p.textMuted,
                                size: r.icon(20),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(message: e.toString()),
            ),
            if (_loadingStandings)
              Container(
                color: Colors.black45,
                child: Center(child: CircularProgressIndicator(color: p.iosBlue)),
              ),
          ],
        ),
      ),
    );
  }
}

class ResultsStandingsSheet extends ConsumerWidget {
  final Event event;

  const ResultsStandingsSheet({super.key, required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserRoleProvider);
    final resultsAsync = ref.watch(eventResultsWithDetailsProvider(event.id));
    final r = context.r;
    final p = context.palette;
    final isPublished = event.status == EventStatus.resultsPublished;

    // To get the user's branch for highlighting
    final profile = ref.watch(currentProfileProvider);
    final userBranch = _getUserBranch(profile);

    return ClayCard(
      color: p.card,
      borderRadius: r.radius(24),
      padding: EdgeInsets.fromLTRB(r.w(20), r.h(24), r.w(20), r.h(24) + r.bottomSafeArea),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.name,
                      style: GoogleFonts.inter(
                        fontSize: r.sp(20),
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    SizedBox(height: r.h(2)),
                    Text(
                      '${event.category.label} • Results Standing',
                      style: GoogleFonts.inter(
                        color: p.textSecondary,
                        fontSize: r.sp(12),
                      ),
                    ),
                  ],
                ),
              ),
              CircleIconButton(
                icon: Icons.close,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          SizedBox(height: r.h(12)),
          // Show Last Updated Timestamp
          Text(
            'Last updated: ${AppUtils.formatDateTime(event.updatedAt)}',
            style: GoogleFonts.inter(
              color: p.textMuted,
              fontSize: r.sp(10.5),
              fontStyle: FontStyle.italic,
            ),
          ),
          SizedBox(height: r.h(20)),
          Flexible(
            child: !isPublished
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: r.h(30)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.hourglass_empty_rounded,
                            color: p.textMuted,
                            size: r.icon(48),
                          ),
                          SizedBox(height: r.h(16)),
                          Text(
                            'Results have not been published yet.',
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontSize: r.sp(14),
                              fontWeight: FontWeight.w700,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: r.h(6)),
                          Text(
                            'The event rankings will appear here once official points are submitted.',
                            style: GoogleFonts.inter(
                              color: p.textSecondary,
                              fontSize: r.sp(11.5),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : resultsAsync.when(
                    data: (results) {
                      final standings = AppUtils.calculateEventStandings(results);
                      
                      return SingleChildScrollView(
                        child: ClayInsetCard(
                          borderRadius: r.radius(12),
                          padding: EdgeInsets.symmetric(vertical: r.h(12), horizontal: r.w(8)),
                          child: Table(
                            columnWidths: const {
                              0: FlexColumnWidth(1.2), // Rank / Medal
                              1: FlexColumnWidth(3),   // Department Name
                              2: FlexColumnWidth(1.2), // Branch code
                              3: FlexColumnWidth(1.2), // Points
                            },
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                            border: TableBorder.symmetric(
                              inside: BorderSide(color: p.borderSoft, width: 1),
                            ),
                            children: [
                              TableRow(
                                decoration: BoxDecoration(
                                  color: p.strip,
                                ),
                                children: [
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: r.h(8)),
                                    child: _tableHeader(context, 'Rank', r),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: r.h(8)),
                                    child: _tableHeader(context, 'Department', r),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: r.h(8)),
                                    child: _tableHeader(context, 'Code', r),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: r.h(8)),
                                    child: _tableHeader(context, 'Total', r),
                                  ),
                                ],
                              ),
                              ...standings.map((standing) {
                                final branch = standing['branch'] as String;
                                final name = standing['name'] as String;
                                final points = standing['points'] as int;
                                final rank = standing['rank'] as int;
                                final isTie = standing['isTie'] as bool;
                                
                                final isMyBranch = userBranch != null && branch.toUpperCase() == userBranch.toUpperCase();
                                
                                return TableRow(
                                  decoration: BoxDecoration(
                                    color: isMyBranch ? p.blueBg : null,
                                  ),
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.symmetric(vertical: r.h(10)),
                                      child: Center(
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _getRankWidget(rank, r),
                                            if (isTie)
                                              Text(
                                                '=',
                                                style: GoogleFonts.inter(
                                                  color: p.amberFg,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: r.sp(12),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(vertical: r.h(10), horizontal: r.w(6)),
                                      child: Text(
                                        name,
                                        style: GoogleFonts.inter(
                                          color: isMyBranch ? p.blueFg : p.textPrimary,
                                          fontWeight: isMyBranch ? FontWeight.w700 : FontWeight.w500,
                                          fontSize: r.sp(11.5),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(vertical: r.h(10)),
                                      child: Center(
                                        child: Text(
                                          branch,
                                          style: GoogleFonts.inter(
                                            color: isMyBranch ? p.blueFg : p.textSecondary,
                                            fontWeight: isMyBranch ? FontWeight.w700 : FontWeight.normal,
                                            fontSize: r.sp(11),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(vertical: r.h(10)),
                                      child: Center(
                                        child: Text(
                                          '$points',
                                          style: GoogleFonts.inter(
                                            color: points > 0 ? p.greenFg : p.textMuted,
                                            fontWeight: FontWeight.w700,
                                            fontSize: r.sp(12),
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                      );
                    },
                    loading: () => const LoadingView(),
                    error: (e, _) => ErrorView(message: e.toString()),
                  ),
          ),
          SizedBox(height: r.h(16)),
          // Manage Results / score entry for admins
          if (role.canManageResults) ...[
            ClayButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/results/score/${event.id}');
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.edit_note_rounded, size: r.icon(18)),
                  SizedBox(width: r.w(8)),
                  Text(isPublished ? 'Edit Results' : 'Manage Results'),
                ],
              ),
            ),
            SizedBox(height: r.h(10)),
          ],
          ClayButton(
            onPressed: () {
              Navigator.pop(context);
              context.push('/certificates');
            },
            isGhost: role.canManageResults,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.workspace_premium_rounded, size: r.icon(16)),
                SizedBox(width: r.w(8)),
                const Text('View Certificates'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableHeader(BuildContext context, String text, Responsive r) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: context.palette.textPrimary,
        fontSize: r.sp(11),
        fontWeight: FontWeight.w700,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _getRankWidget(int rank, Responsive r) {
    if (rank == 1) {
      return Text('🥇', style: TextStyle(fontSize: r.sp(16)));
    } else if (rank == 2) {
      return Text('🥈', style: TextStyle(fontSize: r.sp(16)));
    } else if (rank == 3) {
      return Text('🥉', style: TextStyle(fontSize: r.sp(16)));
    } else {
      return Text(
        '$rank',
        style: GoogleFonts.inter(
          color: LitColors.ash,
          fontWeight: FontWeight.w700,
          fontSize: r.sp(12),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }
  }

  String? _getUserBranch(Profile? profile) {
    if (profile == null || profile.usn == null) return null;
    final usn = profile.usn!.toUpperCase();
    if (usn.contains('CS')) return 'CSE';
    if (usn.contains('IS')) return 'ISE';
    if (usn.contains('EC')) return 'ECE';
    if (usn.contains('EE')) return 'EE';
    if (usn.contains('ME')) return 'ME';
    if (usn.contains('CV') || usn.contains('CE')) return 'CV';
    if (usn.contains('CI')) return 'CI';
    if (usn.contains('CB')) return 'CB';
    if (usn.contains('RI')) return 'RI';
    if (usn.contains('VL')) return 'VL';
    if (usn.contains('EI')) return 'EI';
    return null;
  }
}
