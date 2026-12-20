import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/theme/theme.dart';
import '../providers/admin_providers.dart';
import '../../auth/providers/auth_settings_provider.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/common_widgets.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = Responsive(context);
    final membersAsync = ref.watch(memberListProvider);
    final auditLogsAsync = ref.watch(auditLogsProvider);
    final archivesAsync = ref.watch(yearlyArchivesProvider);

    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Admin Console',
        showBack: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: StatusChip(label: 'Super Admin', color: p.blueFg),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: p.accentDark,
          onRefresh: () async {
            ref.invalidate(memberListProvider);
            ref.invalidate(auditLogsProvider);
            ref.invalidate(yearlyArchivesProvider);
            await Future.wait([
              ref.read(memberListProvider.future),
              ref.read(auditLogsProvider.future),
              ref.read(yearlyArchivesProvider.future),
            ]);
          },
          child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Overview Stats Cards
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: membersAsync.when(
                  data: (members) {
                    final activeCount = members
                        .where((m) => m.status == MemberStatus.active)
                        .length;
                    return SurfaceStrip(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '${members.length}',
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                                Text(
                                  'members',
                                  style: GoogleFonts.inter(color: p.textSecondary, fontSize: 10.5),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.symmetric(
                                  vertical: BorderSide(color: p.borderSoft),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$activeCount',
                                    style: GoogleFonts.inter(
                                      color: p.greenFg,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  Text(
                                    'roles active',
                                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: auditLogsAsync.when(
                              data: (logs) => Column(
                                children: [
                                  Text(
                                    '${logs.length}',
                                    style: GoogleFonts.inter(
                                      color: p.textPrimary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  Text(
                                    'audit events',
                                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 10.5),
                                  ),
                                ],
                              ),
                              loading: () => const SizedBox(height: 28),
                              error: (_, __) => const SizedBox(height: 28),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                  loading: () => const LoadingView(),
                  error: (e, _) => Text('Error loading stats: $e',
                      style: GoogleFonts.inter(color: p.redFg)),
                ),
              ),
            ),

            // Fest years quick pill
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: archivesAsync.when(
                  data: (archives) => ClayCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Fest Database Years',
                            style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary)),
                        StatusChip(label: '${archives.length} / 4 Years', color: p.amberFg),
                      ],
                    ),
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
              ),
            ),

            // Authentication Control (Super Admin)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: _AuthControlSummaryCard(
                  onManage: () => context.push('/admin/auth-control'),
                ),
              ),
            ),

            // Quick Actions Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Text(
                  'Administrative Controls',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ),

            // Quick Actions Grid
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: r.w(16)),
              sliver: SliverGrid.count(
                crossAxisCount: r.isSmall ? 1 : 2,
                mainAxisSpacing: r.h(10),
                crossAxisSpacing: r.w(10),
                childAspectRatio: r.isSmall ? 2.1 : 1.32,
                children: [
                  _buildQuickActionCard(
                    context,
                    title: 'Auth Control',
                    subtitle: 'Open or close sign-in & registration',
                    icon: Icons.lock_clock_rounded,
                    color: p.blueFg,
                    route: '/admin/auth-control',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Member Visibility',
                    subtitle: 'Control what members see on dashboard',
                    icon: Icons.visibility_rounded,
                    color: const Color(0xFF6366F1),
                    route: '/admin/visibility',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Pending Profiles',
                    subtitle: 'Review new member profile requests',
                    icon: Icons.person_add_alt_1_rounded,
                    color: p.amberFg,
                    route: '/admin/pending',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Members & Roles',
                    subtitle: '18 UserRole tiers & active status',
                    icon: Icons.group_add_rounded,
                    color: p.textPrimary,
                    route: '/admin/members',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Points Mgmt',
                    subtitle: 'Award or deduct club points',
                    icon: Icons.workspace_premium_rounded,
                    color: p.amberFg,
                    route: '/admin/points',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Yearly Database',
                    subtitle: 'Tenure rollover & archive',
                    icon: Icons.cloud_done_rounded,
                    color: p.iosBlue,
                    route: '/admin/yearly',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Historical Import',
                    subtitle: 'CSV / XLSX batch tool',
                    icon: Icons.upload_file_rounded,
                    color: p.greenFg,
                    route: '/admin/import',
                  ),
                  _buildQuickActionCard(
                    context,
                    title: 'Rulebook Mgmt',
                    subtitle: 'Upload and publish PDF rulebook',
                    icon: Icons.picture_as_pdf_rounded,
                    color: p.greenFg,
                    route: '/admin/rulebook',
                  ),
                ],
              ),
            ),

            // Audit Logs & Activity Feed Section
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Governance Audit Log',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: p.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push('/admin/audit'),
                      child: Text(
                        'View All →',
                        style: GoogleFonts.inter(
                          color: p.iosBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              sliver: auditLogsAsync.when(
                data: (logs) {
                  if (logs.isEmpty) {
                    return SliverToBoxAdapter(
                      child: ClayCard(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No audit logs available',
                            style: GoogleFonts.inter(color: p.textSecondary),
                          ),
                        ),
                      ),
                    );
                  }

                  final recentLogs = logs.take(5).toList();
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => IosAppear(
                        index: index,
                        child: _buildAuditListItem(context, recentLogs[index]),
                      ),
                      childCount: recentLogs.length,
                    ),
                  );
                },
                loading: () => const SliverToBoxAdapter(child: LoadingView()),
                error: (e, _) => SliverToBoxAdapter(
                  child: Center(
                    child: Text('Failed to load audit logs: $e',
                        style: GoogleFonts.inter(color: p.redFg)),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: r.listBottomPadding)),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String route,
  }) {
    final p = context.palette;
    final r = context.r;
    return IosAppear(
      index: 2,
      child: ClayCard(
        onTap: () => context.push(route),
        padding: EdgeInsets.all(r.w(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: r.icon(20)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontSize: r.sp(13),
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: p.textSecondary,
                  fontSize: r.sp(11),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildAuditListItem(BuildContext context, AuditExtended log) {
    final p = context.palette;
    final dateStr = DateFormat('MMM d, h:mm a').format(log.createdAt);

    IconData actionIcon;
    Color iconColor;
    switch (log.action.toUpperCase()) {
      case 'CREATE':
        actionIcon = Icons.add_circle_outline_rounded;
        iconColor = p.greenFg;
        break;
      case 'UPDATE':
        actionIcon = Icons.edit_note_rounded;
        iconColor = p.blueFg;
        break;
      case 'DELETE':
        actionIcon = Icons.remove_circle_outline_rounded;
        iconColor = p.redFg;
        break;
      default:
        actionIcon = Icons.history_rounded;
        iconColor = p.textSecondary;
    }

    return ClayCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(actionIcon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${log.action} ${log.entityType.toUpperCase()}',
                      style: GoogleFonts.inter(
                        color: p.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      dateStr,
                      style: GoogleFonts.inter(
                        color: p.textMuted,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _getAuditSummary(log),
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                if (log.userEmail != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'By ${log.userEmail}',
                    style: GoogleFonts.inter(
                      color: p.iosBlue,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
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

  String _getAuditSummary(AuditExtended log) {
    if (log.newValue != null) {
      if (log.entityType == 'member_assignments') {
        final role = log.newValue!['role'] ?? 'Unknown';
        final status = log.newValue!['status'] ?? 'Unknown';
        return 'Role assigned: $role (Status: $status)';
      } else if (log.entityType == 'event_points') {
        final points = log.newValue!['points'] ?? 0;
        final reason = log.newValue!['reason'] ?? '';
        return 'Allocated $points points. Reason: $reason';
      }
    }
    return 'Entity ID: ${log.entityId ?? "unknown"}';
  }
}

class _AuthControlSummaryCard extends ConsumerWidget {
  final VoidCallback onManage;

  const _AuthControlSummaryCard({required this.onManage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final settingsAsync = ref.watch(authSettingsProvider);

    return settingsAsync.when(
      loading: () => const SizedBox(height: 72, child: LoadingView()),
      error: (_, __) => const SizedBox.shrink(),
      data: (settings) {
        return ClayCard(
          onTap: onManage,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.blueBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.lock_clock_rounded, color: p.blueFg, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Authentication Control',
                      style: GoogleFonts.inter(
                        color: p.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusChip(
                          label: 'Sign In: ${settings.signInEnabled ? 'Open' : 'Closed'}',
                          color: settings.signInEnabled ? p.greenFg : p.redFg,
                        ),
                        StatusChip(
                          label: 'Reg: ${settings.registrationEnabled ? 'Open' : 'Closed'}',
                          color: settings.registrationEnabled ? p.greenFg : p.redFg,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textMuted),
            ],
          ),
        );
      },
    );
  }
}
