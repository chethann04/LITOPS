import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/app_utils.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';

class CommandCenterScreen extends ConsumerStatefulWidget {
  final String eventId;
  const CommandCenterScreen({super.key, required this.eventId});
  @override
  ConsumerState<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends ConsumerState<CommandCenterScreen> {
  Event? _event;
  int _regCount = 0;
  int _attCount = 0;
  int _waitCount = 0;
  List<Announcement> _announcements = [];
  List<Incident> _incidents = [];
  RealtimeChannel? _realtimeSub;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _setupRealtime();
    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) _loadData();
    });
  }

  Future<void> _loadData() async {
    try {
      final eventData = await SupabaseConfig.client.from(SupabaseTables.events).select().eq('id', widget.eventId).maybeSingle();
      if (eventData == null) return;
      final regs = await SupabaseConfig.client.from(SupabaseTables.registrations).select('id').eq('event_id', widget.eventId).eq('is_cancelled', false);
      final att = await SupabaseConfig.client.from(SupabaseTables.attendance).select('id').eq('event_id', widget.eventId);
      final wait = await SupabaseConfig.client.from(SupabaseTables.waitingList).select('id').eq('event_id', widget.eventId).eq('is_promoted', false);
      final annData = await SupabaseConfig.client.from(SupabaseTables.announcements).select().eq('event_id', widget.eventId).order('created_at', ascending: false);
      final incData = await SupabaseConfig.client.from(SupabaseTables.incidents).select().eq('event_id', widget.eventId).order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _event = Event.fromJson(eventData);
          _regCount = (regs as List).length;
          _attCount = (att as List).length;
          _waitCount = (wait as List).length;
          _announcements = (annData as List).map((a) => Announcement.fromJson(a)).toList();
          _incidents = (incData as List).map((i) => Incident.fromJson(i)).toList();
        });
      }
    } catch (e) {
      debugPrint('Command center auto-refresh error: $e');
    }
  }

  void _setupRealtime() {
    try {
      _realtimeSub = SupabaseConfig.client.channel('command_center_${widget.eventId}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseTables.registrations,
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'event_id', value: widget.eventId),
            callback: (payload) => _loadData(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: SupabaseTables.attendance,
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'event_id', value: widget.eventId),
            callback: (payload) => _loadData(),
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    if (_realtimeSub != null) SupabaseConfig.client.removeChannel(_realtimeSub!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.r;
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: _event != null ? 'Command Center: ${_event!.name}' : 'Command Center',
        showBack: true,
      ),
      body: _event == null ? const LoadingView() : RefreshIndicator(
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: r.pageInsets,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Live Stats Grid layout
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: r.gridColumns(small: 2, medium: 3, large: 4),
                crossAxisSpacing: r.w(8),
                mainAxisSpacing: r.w(8),
                childAspectRatio: 1.5,
                children: [
                  StatCard(title: 'Registrations', value: '$_regCount', icon: Icons.people),
                  StatCard(title: 'Attendance', value: '$_attCount', icon: Icons.check_circle),
                  StatCard(title: 'Waiting', value: '$_waitCount', icon: Icons.hourglass_empty),
                  StatCard(title: 'Attendance %', value: _regCount > 0 ? '${((_attCount / _regCount) * 100).toStringAsFixed(0)}%' : '0%', icon: Icons.pie_chart),
                  StatCard(title: 'Status', value: _event!.status.label, icon: Icons.info),
                  StatCard(title: 'Incidents', value: '${_incidents.length}', icon: Icons.warning),
                ],
              ),
              SizedBox(height: r.h(20)),

              // Announcements Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Announcements', style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: r.sp(15), color: p.textPrimary)),
                  IconButton(
                    icon: Icon(Icons.add, color: p.iosBlue, size: r.icon(20)),
                    onPressed: _addAnnouncement,
                  ),
                ],
              ),
              SizedBox(height: r.h(8)),
              if (_announcements.isEmpty)
                Padding(
                  padding: EdgeInsets.only(bottom: r.h(16)),
                  child: Text('No announcements posted yet.', style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(12))),
                ),
              ..._announcements.map((a) => ClayCard(
                    margin: EdgeInsets.only(bottom: r.h(10)),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: EdgeInsets.all(r.w(8)),
                        decoration: BoxDecoration(
                          color: p.subtle,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.campaign, color: a.priority >= 3 ? p.redFg : p.amberFg, size: r.icon(20)),
                      ),
                      title: Text(a.title, style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: p.textPrimary, fontSize: r.sp(13.5))),
                      subtitle: Text(
                        '${a.message}\n${AppUtils.formatTimeAgo(a.createdAt)}',
                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(11.5)),
                      ),
                    ),
                  )),

              SizedBox(height: r.h(16)),
              // Incidents Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Incidents', style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: r.sp(15), color: p.textPrimary)),
                  IconButton(
                    icon: Icon(Icons.add, color: p.redFg, size: r.icon(20)),
                    onPressed: _addIncident,
                  ),
                ],
              ),
              SizedBox(height: r.h(8)),
              if (_incidents.isEmpty)
                Text('No incident reports.', style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(12))),
              ..._incidents.map((i) => ClayCard(
                    margin: EdgeInsets.only(bottom: r.h(10)),
                    borderColor: i.resolved ? p.greenFg.withValues(alpha: 0.4) : p.redFg.withValues(alpha: 0.4),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        i.resolved ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
                        color: i.resolved ? p.greenFg : p.redFg,
                        size: r.icon(24),
                      ),
                      title: Text(i.title, style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: p.textPrimary, fontSize: r.sp(13.5))),
                      subtitle: Text(
                        '${i.description}\nSeverity: ${i.severity}/5',
                        style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(11.5)),
                      ),
                      trailing: i.resolved
                          ? const StatusChip(label: 'Resolved')
                          : IconButton(
                              icon: Icon(Icons.check, color: p.greenFg),
                              onPressed: () async {
                                await SupabaseConfig.client.from(SupabaseTables.incidents).update({'resolved': true}).eq('id', i.id);
                                _loadData();
                              },
                            ),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  void _addAnnouncement() {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final r = context.r;
    final p = context.palette;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r.radius(22)),
          side: BorderSide(color: p.borderSoft, width: 1.2),
        ),
        title: Text('New Announcement', style: GoogleFonts.inter(color: p.textPrimary, fontSize: r.sp(16), fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClayTextField(controller: titleCtrl, hintText: 'Title'),
            SizedBox(height: r.h(10)),
            ClayTextField(controller: msgCtrl, hintText: 'Message'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
          ),
          ClayButton(
            width: r.w(80),
            height: r.h(38),
            onPressed: () async {
              if (titleCtrl.text.isEmpty || msgCtrl.text.isEmpty) return;
              final profile = ref.read(currentProfileProvider);
              await SupabaseConfig.client.from(SupabaseTables.announcements).insert({
                'event_id': widget.eventId, 'title': titleCtrl.text, 'message': msgCtrl.text, 'created_by': profile!.id,
              });
              Navigator.pop(ctx);
              _loadData();
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }

  void _addIncident() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    int severity = 3;
    final r = context.r;
    final p = context.palette;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(r.radius(22)),
            side: BorderSide(color: p.borderSoft, width: 1.2),
          ),
          title: Text('Report Incident', style: GoogleFonts.inter(color: p.textPrimary, fontSize: r.sp(16), fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClayTextField(controller: titleCtrl, hintText: 'Title'),
              SizedBox(height: r.h(10)),
              ClayTextField(controller: descCtrl, hintText: 'Description'),
              SizedBox(height: r.h(12)),
              Row(
                children: [
                  Text('Severity:', style: GoogleFonts.inter(color: p.textSecondary, fontSize: r.sp(12))),
                  SizedBox(width: r.w(8)),
                  Expanded(
                    child: Slider(
                      value: severity.toDouble(),
                      min: 1,
                      max: 5,
                      divisions: 4,
                      activeColor: p.redFg,
                      inactiveColor: p.subtle,
                      label: 'Severity: $severity',
                      onChanged: (v) => setS(() => severity = v.round()),
                    ),
                  ),
                  Text('$severity', style: GoogleFonts.inter(color: p.textPrimary, fontSize: r.sp(12), fontWeight: FontWeight.w700)),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            ClayButton(
              width: r.w(90),
              height: r.h(38),
              isDanger: true,
              onPressed: () async {
                if (titleCtrl.text.isEmpty || descCtrl.text.isEmpty) return;
                final profile = ref.read(currentProfileProvider);
                await SupabaseConfig.client.from(SupabaseTables.incidents).insert({
                  'event_id': widget.eventId, 'title': titleCtrl.text, 'description': descCtrl.text, 'severity': severity, 'reported_by': profile!.id,
                });
                Navigator.pop(ctx);
                _loadData();
              },
              child: const Text('Report'),
            ),
          ],
        ),
      ),
    );
  }
}
