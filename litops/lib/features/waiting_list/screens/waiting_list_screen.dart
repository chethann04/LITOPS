import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';

class WaitingListScreen extends ConsumerStatefulWidget {
  final String eventId;
  const WaitingListScreen({super.key, required this.eventId});
  @override
  ConsumerState<WaitingListScreen> createState() => _WaitingListScreenState();
}

class _WaitingListScreenState extends ConsumerState<WaitingListScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _loadList(); }

  Future<void> _loadList() async {
    setState(() => _loading = true);
    final data = await SupabaseConfig.client.from(SupabaseTables.waitingList)
        .select('*,student_master(name,usn,branch)').eq('event_id', widget.eventId).eq('is_promoted', false).order('position');
    setState(() { _entries = List<Map<String, dynamic>>.from(data as List); _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: const LitLifeAppBar(title: 'Waiting List', showBack: true),
      body: _loading ? const LoadingView() : _entries.isEmpty
          ? const EmptyView(icon: Icons.hourglass_empty, title: 'Waiting list is empty')
          : RefreshIndicator(
              onRefresh: _loadList,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _entries.length,
                itemBuilder: (ctx, i) {
                  final entry = _entries[i];
                  final student = entry['student_master'] as Map<String, dynamic>?;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ClayCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: p.amberBg,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${entry['position']}',
                              style: TextStyle(
                                color: p.amberFg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  student?['name'] ?? 'Unknown',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${student?['usn'] ?? ''} • ${student?['branch'] ?? ''}',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.hourglass_empty, color: p.amberFg, size: 18),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
