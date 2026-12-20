import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/responsive.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final profile = ref.watch(currentProfileProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final offlineBox = Hive.box('offline_attendance');
    final offlineCount = offlineBox.length;
    final r = context.r;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: const LitLifeAppBar(
        title: 'Settings',
        showBack: true,
      ),
      body: ListView(
        padding: EdgeInsets.only(
          left: r.w(16),
          right: r.w(16),
          top: r.h(8),
          bottom: r.listBottomPadding,
        ),
        children: [
          const IosLargeTitleHeader(title: 'Settings'),
          // Top iOS Profile Identity Card
          IosGroupedSection(
            children: [
              InkWell(
                onTap: () => context.go('/profile'),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: r.w(16), vertical: r.h(14)),
                  child: Row(
                    children: [
                      UserAvatar(
                        name: profile?.fullName ?? 'U',
                        imageUrl: profile?.photoUrl,
                        radius: 26,
                      ),
                      SizedBox(width: r.w(14)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile?.fullName ?? 'LitOps Member',
                              style: GoogleFonts.inter(
                                color: p.textPrimary,
                                fontSize: r.sp(16),
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                            SizedBox(height: r.h(2)),
                            Text(
                              profile?.email ?? 'Tap to view member profile',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: p.textMuted,
                        size: r.icon(20),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: r.h(20)),
          IosGroupedSection(
            title: 'APPEARANCE',
            dividerIndent: 58,
            children: [
              IosListRow(
                leading: IosSquircleIcon(
                  icon: isDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  backgroundColor: isDark
                      ? const Color(0xFF5856D6)
                      : const Color(0xFFFF9500),
                ),
                title: 'Dark Theme',
                subtitle: isDark ? 'Monochrome dark mode' : 'Crisp light canvas',
                trailing: ClaySwitch(
                  value: isDark,
                  onChanged: (val) =>
                      ref.read(themeModeProvider.notifier).setDark(val),
                ),
              ),
            ],
          ),

          SizedBox(height: r.h(20)),
          IosGroupedSection(
            title: 'ACCOUNT & ACCESS',
            dividerIndent: 58,
            children: [
              IosListRow(
                leading: IosSquircleIcon(
                  icon: Icons.person_rounded,
                  backgroundColor: p.iosBlue,
                ),
                title: 'Member Profile',
                trailingText: profile?.usn ?? profile?.role.label ?? '',
                showChevron: true,
                onTap: () => context.go('/profile'),
              ),
              IosListRow(
                leading: const IosSquircleIcon(
                  icon: Icons.verified_user_rounded,
                  backgroundColor: LitOpsTokens.iosGreen,
                ),
                title: 'Access Role',
                trailingText: profile?.role.label ?? 'Member',
              ),
            ],
          ),

          SizedBox(height: r.h(20)),
          IosGroupedSection(
            title: 'OPERATIONS & SYNC',
            dividerIndent: 58,
            children: [
              IosListRow(
                leading: IosSquircleIcon(
                  icon: Icons.cloud_sync_rounded,
                  backgroundColor: offlineCount > 0
                      ? const Color(0xFFFF9500)
                      : LitOpsTokens.iosGreen,
                ),
                title: 'Offline Attendance',
                subtitle: '$offlineCount records waiting to sync',
                trailing: offlineCount > 0
                    ? IosPillButton(
                        label: 'Sync Now',
                        backgroundColor: p.accentDark,
                        textColor: p.accentDarkFg,
                        onTap: () => _syncOffline(context),
                      )
                    : const Icon(Icons.check_circle_rounded,
                        color: LitOpsTokens.iosGreen, size: 20),
              ),
              if (profile?.role.canManageDatabase == true)
                IosListRow(
                  leading: const IosSquircleIcon(
                    icon: Icons.storage_rounded,
                    backgroundColor: Color(0xFF5856D6),
                  ),
                  title: 'Student Database',
                  subtitle: 'Import, edit & master directory',
                  showChevron: true,
                  onTap: () => context.push('/students/manage'),
                ),
              IosListRow(
                leading: const IosSquircleIcon(
                  icon: Icons.notifications_rounded,
                  backgroundColor: LitOpsTokens.iosDestructiveRed,
                ),
                title: 'Notification Inbox',
                subtitle: 'Alerts, fest broadcasts & updates',
                showChevron: true,
                onTap: () => _showNotifications(context),
              ),
            ],
          ),

          SizedBox(height: r.h(20)),
          const IosGroupedSection(
            title: 'ABOUT',
            children: [
              IosListRow(
                title: 'Platform',
                trailingText: 'LITOPS · MCE',
              ),
              IosListRow(
                title: 'Version',
                trailingText: '2.4.0',
              ),
              IosListRow(
                title: 'Backend',
                trailingText: 'Supabase + FCM',
              ),
            ],
          ),

          SizedBox(height: r.h(22)),
          IosGroupedSection(
            children: [
              InkWell(
                onTap: () => _confirmLogout(context, ref),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: r.h(14)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.logout_rounded,
                        color: LitOpsTokens.iosDestructiveRed,
                        size: 17,
                      ),
                      SizedBox(width: r.w(8)),
                      Text(
                        'Sign Out',
                        style: GoogleFonts.inter(
                          color: LitOpsTokens.iosDestructiveRed,
                          fontSize: r.sp(15),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: r.h(24)),
        ],
      ),
    );
  }

  Future<void> _syncOffline(BuildContext context) async {
    final box = Hive.box('offline_attendance');
    final keys = box.keys.toList();
    final total = keys.length;
    final keysToDelete = [];
    int synced = 0;
    int failed = 0;

    final toastId = AppToast.startTask(
      context,
      total == 0 ? 'Checking offline records...' : 'Syncing 0 of $total...',
      title: 'Syncing Attendance',
      type: ToastType.updating,
      progress: total == 0 ? null : 0.0,
    );

    for (var i = 0; i < total; i++) {
      final key = keys[i];
      final record = box.get(key);
      if (record != null) {
        try {
          await SupabaseConfig.client.from(SupabaseTables.attendance).insert({
            'event_id': record['event_id'],
            'registration_id': record['registration_id'],
            'student_id': record['student_id'],
            'marked_by': record['marked_by'],
            'method': record['method'] ?? 'barcode',
            'is_offline': true,
            'synced_at': DateTime.now().toIso8601String(),
          });
          keysToDelete.add(key);
          synced++;
        } catch (_) {
          failed++;
        }
      }
      AppToast.updateProgress(
        toastId,
        progress: (i + 1) / total,
        message: 'Synced ${i + 1} of $total...',
      );
    }

    for (var key in keysToDelete) {
      await box.delete(key);
    }

    final msg = 'Synced: $synced, Failed: $failed';
    AppToast.finishTask(
      toastId,
      msg,
      title: failed > 0 ? 'Sync Complete' : 'Synced',
      type: failed > 0 ? ToastType.warning : ToastType.success,
    );
  }

  Future<void> _showNotifications(BuildContext context) async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NotificationsSheet(userId: userId),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    await ConfirmDialog.show(
      context,
      title: 'Sign Out',
      message: 'Are you sure you want to sign out?',
      confirmText: 'Sign Out',
      confirmColor: LitColors.coral,
      onConfirm: () => ref.read(authStateProvider.notifier).signOut(),
    );
  }
}

class NotificationsSheet extends StatefulWidget {
  final String userId;
  const NotificationsSheet({super.key, required this.userId});

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  List<dynamic> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      final data = await SupabaseConfig.client
          .from(SupabaseTables.notifications)
          .select()
          .eq('user_id', widget.userId)
          .order('created_at', ascending: false)
          .limit(30);

      if (mounted) {
        setState(() {
          _notifications = data as List<dynamic>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _markAsRead(String id) async {
    try {
      await SupabaseConfig.client
          .from(SupabaseTables.notifications)
          .update({'is_read': true})
          .eq('id', id);

      setState(() {
        final index = _notifications.indexWhere((n) => n['id'] == id);
        if (index != -1) {
          _notifications[index]['is_read'] = true;
        }
      });
    } catch (_) {}
  }

  Future<void> _markAllAsRead() async {
    try {
      final unreadIds =
          _notifications.where((n) => n['is_read'] != true).map((n) => n['id']).toList();
      if (unreadIds.isEmpty) return;

      await SupabaseConfig.client
          .from(SupabaseTables.notifications)
          .update({'is_read': true})
          .eq('user_id', widget.userId)
          .eq('is_read', false);

      setState(() {
        for (final n in _notifications) {
          n['is_read'] = true;
        }
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = context.r;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(LitOpsTokens.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderSoft, width: 1.0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(height: r.h(12)),
          Container(
            width: r.w(40),
            height: r.h(4),
            decoration: BoxDecoration(
              color: p.borderStrong,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          SizedBox(height: r.h(14)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: r.w(20)),
            child: Row(
              children: [
                Text(
                  'Notifications',
                  style: GoogleFonts.inter(
                    fontSize: r.sp(17),
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: p.textPrimary,
                  ),
                ),
                const Spacer(),
                if (_notifications.any((n) => n['is_read'] != true))
                  TextButton(
                    onPressed: _markAllAsRead,
                    child: Text(
                      'Mark all read',
                      style: GoogleFonts.inter(
                        fontSize: r.sp(11.5),
                        fontWeight: FontWeight.w600,
                        color: p.iosBlue,
                      ),
                    ),
                  ),
                CircleIconButton(
                  icon: Icons.close_rounded,
                  size: 34,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          SizedBox(height: r.h(10)),
          Divider(height: 1, color: p.borderSoft),
          Expanded(
            child: _isLoading
                ? const LoadingView()
                : _notifications.isEmpty
                    ? const EmptyView(
                        icon: Icons.notifications_off_outlined,
                        title: "You're all caught up!",
                        subtitle: 'No notifications right now.',
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          r.w(16),
                          r.h(14),
                          r.w(16),
                          r.h(16) + r.bottomSafeArea,
                        ),
                        itemCount: _notifications.length,
                        separatorBuilder: (_, __) => SizedBox(height: r.h(10)),
                        itemBuilder: (context, index) {
                          final n = _notifications[index];
                          final isRead = n['is_read'] == true;
                          final date = DateTime.parse(n['created_at']).toLocal();

                          final diff = DateTime.now().difference(date);
                          String timeAgo;
                          if (diff.inDays > 0) {
                            timeAgo = '${diff.inDays}d ago';
                          } else if (diff.inHours > 0) {
                            timeAgo = '${diff.inHours}h ago';
                          } else if (diff.inMinutes > 0) {
                            timeAgo = '${diff.inMinutes}m ago';
                          } else {
                            timeAgo = 'Just now';
                          }

                          final title = n['title'] as String? ?? 'Notification';
                          final isResult = title.toLowerCase().contains('result');
                          final iconColor = isResult
                              ? p.amberFg
                              : (isRead ? p.textMuted : p.iosBlue);

                          return InkWell(
                            onTap: () {
                              if (!isRead) _markAsRead(n['id']);
                            },
                            borderRadius:
                                BorderRadius.circular(LitOpsTokens.subtleRadius),
                            child: Container(
                              padding: EdgeInsets.all(r.w(14)),
                              decoration: BoxDecoration(
                                color: isRead ? p.subtle : p.card,
                                borderRadius:
                                    BorderRadius.circular(LitOpsTokens.subtleRadius),
                                border: Border.all(
                                  color: isRead
                                      ? p.borderSoft
                                      : p.iosBlue.withValues(alpha: 0.35),
                                  width: isRead ? 1.0 : 1.3,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: r.w(36),
                                    height: r.w(36),
                                    decoration: BoxDecoration(
                                      color: iconColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      isResult
                                          ? Icons.emoji_events_rounded
                                          : (isRead
                                              ? Icons.notifications_none_rounded
                                              : Icons.notifications_active_rounded),
                                      color: iconColor,
                                      size: r.icon(18),
                                    ),
                                  ),
                                  SizedBox(width: r.w(12)),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                title,
                                                style: GoogleFonts.inter(
                                                  color: p.textPrimary,
                                                  fontWeight: isRead
                                                      ? FontWeight.w600
                                                      : FontWeight.w700,
                                                  fontSize: r.sp(13),
                                                ),
                                              ),
                                            ),
                                            if (!isRead)
                                              Container(
                                                width: 7,
                                                height: 7,
                                                margin: EdgeInsets.symmetric(
                                                    horizontal: r.w(6)),
                                                decoration: BoxDecoration(
                                                  color: p.redFg,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            Text(
                                              timeAgo,
                                              style: GoogleFonts.inter(
                                                color: p.textMuted,
                                                fontSize: r.sp(10.5),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: r.h(4)),
                                        Text(
                                          n['message'] ?? '',
                                          style: GoogleFonts.inter(
                                            color: isRead
                                                ? p.textSecondary
                                                : p.textPrimary.withValues(alpha: 0.85),
                                            fontSize: r.sp(12),
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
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
