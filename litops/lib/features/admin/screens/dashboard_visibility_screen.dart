import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../providers/visibility_settings_provider.dart';

class DashboardVisibilityScreen extends ConsumerStatefulWidget {
  const DashboardVisibilityScreen({super.key});

  @override
  ConsumerState<DashboardVisibilityScreen> createState() =>
      _DashboardVisibilityScreenState();
}

class _DashboardVisibilityScreenState
    extends ConsumerState<DashboardVisibilityScreen> {
  int _selectedYear = 1;
  final Set<String> _savingKeys = {};
  bool _isResetting = false;

  Future<void> _toggle(String baseKey, String label, bool value) async {
    final year = _selectedYear;
    final scopedKey = DashboardVisibility.keyForYear(year, baseKey);
    if (_savingKeys.contains(scopedKey)) return;

    setState(() => _savingKeys.add(scopedKey));
    final yearName = DashboardVisibility.yearLabel(year);
    final toastId = AppToast.startTask(
      context,
      '$yearName · Updating "$label"...',
      title: 'Saving Visibility',
      type: ToastType.updating,
    );
    try {
      await setYearVisibilityFlag(year, baseKey, value);
      ref.invalidate(visibilitySettingsRowsProvider);
      AppToast.finishTask(
        toastId,
        '$yearName · $label is now ${value ? 'visible' : 'hidden'}',
        title: 'Updated',
        type: value ? ToastType.success : ToastType.warning,
      );
    } catch (e) {
      AppToast.finishTask(
        toastId,
        'Failed to update $label for $yearName: $e',
        title: 'Save Failed',
        type: ToastType.failed,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) setState(() => _savingKeys.remove(scopedKey));
    }
  }

  Future<void> _resetYear() async {
    if (_isResetting) return;
    final year = _selectedYear;
    final yearName = DashboardVisibility.yearLabel(year);
    setState(() => _isResetting = true);
    final toastId = AppToast.startTask(
      context,
      'Restoring default visibility for $yearName...',
      title: 'Resetting $yearName',
      type: ToastType.processing,
    );
    try {
      await resetYearVisibilityFlags(year);
      ref.invalidate(visibilitySettingsRowsProvider);
      AppToast.finishTask(
        toastId,
        'All dashboard sections and services are visible for $yearName',
        title: 'Reset Complete',
        type: ToastType.success,
      );
    } catch (e) {
      AppToast.finishTask(
        toastId,
        'Reset failed: $e',
        title: 'Error',
        type: ToastType.failed,
      );
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = context.r;
    final v = ref.watch(yearVisibilityProvider(_selectedYear));
    final yearName = DashboardVisibility.yearLabel(_selectedYear);

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: const LitLifeAppBar(
        title: 'Member Visibility',
        showBack: true,
        fallbackRoute: '/admin',
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          r.w(16),
          r.h(12),
          r.w(16),
          r.listBottomPadding,
        ),
        children: [
          ClayCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: p.strip,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.visibility_rounded,
                    size: 18,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Year-Wise Member Controls',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Select a year below. Every toggle syncs live to all $yearName members via Supabase.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: p.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: r.h(14)),

          // Year-wise segmented selector
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.strip,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.borderSoft),
            ),
            child: Row(
              children: [1, 2, 3, 4].map((year) {
                final selected = _selectedYear == year;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedYear = year),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: selected ? p.accentDark : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${year}Y',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: selected ? p.accentDarkFg : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          SizedBox(height: r.h(18)),
          IosGroupedSection(
            title: '${yearName.toUpperCase()} · DASHBOARD SECTIONS',
            dividerIndent: 58,
            children: [
              _row(
                icon: Icons.bar_chart_rounded,
                iconBg: const Color(0xFF6366F1),
                title: 'Stats Overview Strip',
                subtitle: 'Active events, registrations & attendance counts',
                baseKey: DashboardVisibility.kShowStatsStrip,
                value: v.showStatsStrip,
              ),
              _row(
                icon: Icons.grid_view_rounded,
                iconBg: const Color(0xFF16A34A),
                title: 'Quick Services Grid',
                subtitle: 'Shortcut tiles on member home dashboard',
                baseKey: DashboardVisibility.kShowQuickServices,
                value: v.showQuickServices,
              ),
              _row(
                icon: Icons.play_circle_outline_rounded,
                iconBg: const Color(0xFFE11D48),
                title: 'Live & Open Events',
                subtitle: 'Ongoing and registration-open events feed',
                baseKey: DashboardVisibility.kShowOngoingEvents,
                value: v.showOngoingEvents,
              ),
              _row(
                icon: Icons.assignment_ind_outlined,
                iconBg: const Color(0xFFD97706),
                title: 'My Assigned Events',
                subtitle: 'Personal crew assignments for members',
                baseKey: DashboardVisibility.kShowAssignedEvents,
                value: v.showAssignedEvents,
              ),
              _row(
                icon: Icons.emoji_events_rounded,
                iconBg: const Color(0xFFB45309),
                title: 'Live Branch Standings',
                subtitle: 'Leaderboard card & bar chart on dashboard',
                baseKey: DashboardVisibility.kShowLiveStandings,
                value: v.showLiveStandings,
              ),
              _row(
                icon: Icons.picture_as_pdf_rounded,
                iconBg: const Color(0xFF0D9488),
                title: 'Fest Rulebook Card',
                subtitle: 'PDF rulebook shortcut for members',
                baseKey: DashboardVisibility.kShowRulebook,
                value: v.showRulebook,
              ),
            ],
          ),
          SizedBox(height: r.h(20)),
          IosGroupedSection(
            title: '${yearName.toUpperCase()} · QUICK SERVICE TILES',
            dividerIndent: 58,
            children: [
              _row(
                icon: Icons.qr_code_scanner_rounded,
                iconBg: p.accentDark,
                title: 'Scan QR / Register',
                baseKey: DashboardVisibility.kServiceScanQr,
                value: v.showServiceScanQr,
              ),
              _row(
                icon: Icons.calendar_today_rounded,
                iconBg: const Color(0xFF6366F1),
                title: 'Events',
                baseKey: DashboardVisibility.kServiceEvents,
                value: v.showServiceEvents,
              ),
              _row(
                icon: Icons.assignment_ind_rounded,
                iconBg: const Color(0xFFD97706),
                title: 'Assign Crew',
                baseKey: DashboardVisibility.kServiceAssignCrew,
                value: v.showServiceAssignCrew,
              ),
              _row(
                icon: Icons.group_rounded,
                iconBg: const Color(0xFF0D9488),
                title: 'Students',
                baseKey: DashboardVisibility.kServiceStudents,
                value: v.showServiceStudents,
              ),
              _row(
                icon: Icons.emoji_events_rounded,
                iconBg: const Color(0xFF16A34A),
                title: 'Results',
                baseKey: DashboardVisibility.kServiceResults,
                value: v.showServiceResults,
              ),
              _row(
                icon: Icons.analytics_rounded,
                iconBg: const Color(0xFFE11D48),
                title: 'Analytics',
                baseKey: DashboardVisibility.kServiceAnalytics,
                value: v.showServiceAnalytics,
              ),
            ],
          ),
          SizedBox(height: r.h(20)),
          IosGroupedSection(
            title: '${yearName.toUpperCase()} · BOTTOM NAVBAR',
            dividerIndent: 58,
            appearIndex: 2,
            children: [
              _row(
                icon: Icons.grid_view_rounded,
                iconBg: const Color(0xFF6366F1),
                title: 'Events Tab',
                subtitle: 'Show or hide Events tab in bottom dock',
                baseKey: DashboardVisibility.kNavEvents,
                value: v.showNavEvents,
              ),
              _row(
                icon: Icons.emoji_events_rounded,
                iconBg: const Color(0xFFB45309),
                title: 'Rank / Members Tab',
                subtitle: 'Show or hide Leaderboard / Members tab',
                baseKey: DashboardVisibility.kNavLeaderboard,
                value: v.showNavLeaderboard,
              ),
              _row(
                icon: Icons.qr_code_rounded,
                iconBg: p.accentDark,
                title: 'Floating Action Button',
                subtitle: 'Circular QR / Create Event button beside dock',
                baseKey: DashboardVisibility.kNavFab,
                value: v.showNavFab,
              ),
            ],
          ),
          SizedBox(height: r.h(22)),
          ClayButton(
            isGhost: true,
            onPressed: _isResetting ? null : _resetYear,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.restore_rounded, size: 17, color: p.textPrimary),
                const SizedBox(width: 8),
                Text('Reset $yearName to Visible'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required IconData icon,
    required Color iconBg,
    required String title,
    String? subtitle,
    required String baseKey,
    required bool value,
  }) {
    final scopedKey = DashboardVisibility.keyForYear(_selectedYear, baseKey);
    final busy = _savingKeys.contains(scopedKey);
    return IosListRow(
      leading: IosSquircleIcon(
        icon: icon,
        backgroundColor: iconBg,
      ),
      title: title,
      subtitle: subtitle,
      trailing: ClaySwitch(
        value: value,
        onChanged: busy ? (_) {} : (next) => _toggle(baseKey, title, next),
      ),
    );
  }
}
