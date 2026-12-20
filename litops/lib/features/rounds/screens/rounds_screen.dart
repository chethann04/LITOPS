import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';

class RoundsScreen extends ConsumerStatefulWidget {
  final String eventId;
  const RoundsScreen({super.key, required this.eventId});
  @override
  ConsumerState<RoundsScreen> createState() => _RoundsScreenState();
}

class _RoundsScreenState extends ConsumerState<RoundsScreen> {
  List<EventRound> _rounds = [];
  bool _loading = false;

  @override
  void initState() { super.initState(); _loadRounds(); }

  Future<void> _loadRounds() async {
    setState(() => _loading = true);
    final data = await SupabaseConfig.client.from(SupabaseTables.eventRounds).select().eq('event_id', widget.eventId).order('round_number');
    setState(() { _rounds = (data as List).map((r) => EventRound.fromJson(r)).toList(); _loading = false; });
  }

  Future<void> _editRound(EventRound round) async {
    final nameCtrl = TextEditingController(text: round.roundName);
    int roundNum = round.roundNumber;
    final p = context.palette;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: p.borderSoft),
          ),
          title: Text(
            'Edit Round',
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: p.textPrimary),
                decoration: const InputDecoration(labelText: 'Round Name'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: roundNum,
                dropdownColor: p.card,
                style: TextStyle(color: p.textPrimary),
                decoration: const InputDecoration(labelText: 'Round Number'),
                items: List.generate(
                  10,
                  (i) => DropdownMenuItem(
                    value: i + 1,
                    child: Text('Round ${i + 1}'),
                  ),
                ),
                onChanged: (v) => setS(() => roundNum = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                await SupabaseConfig.client
                    .from(SupabaseTables.eventRounds)
                    .update({
                  'round_number': roundNum,
                  'round_name': nameCtrl.text.trim().isNotEmpty
                      ? nameCtrl.text.trim()
                      : 'Round $roundNum',
                }).eq('id', round.id);
                if (ctx.mounted) Navigator.pop(ctx);
                _loadRounds();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteRound(EventRound round) {
    ConfirmDialog.show(
      context,
      title: 'Delete Round',
      message: 'Remove "${round.roundName}" from this event?',
      confirmText: 'Delete',
      confirmColor: LitColors.coral,
      onConfirm: () async {
        await SupabaseConfig.client
            .from(SupabaseTables.eventRounds)
            .delete()
            .eq('id', round.id);
        _loadRounds();
      },
    );
  }

  Future<void> _updateRoundStatus(EventRound round, RoundStatus status) async {
    await SupabaseConfig.client
        .from(SupabaseTables.eventRounds)
        .update({'status': status.value}).eq('id', round.id);
    _loadRounds();
  }

  Future<void> _addRound() async {
    final nameCtrl = TextEditingController();
    int roundNum = _rounds.length + 1;
    showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setS) => AlertDialog(
      title: const Text('Add Round'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Round Name')),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(initialValue: roundNum, decoration: const InputDecoration(labelText: 'Round Number'),
          items: List.generate(10, (i) => DropdownMenuItem(value: i + 1, child: Text('Round ${i + 1}'))), onChanged: (v) => setS(() => roundNum = v!)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ElevatedButton(onPressed: () async {
          await SupabaseConfig.client.from(SupabaseTables.eventRounds).insert({
            'event_id': widget.eventId, 'round_number': roundNum, 'round_name': nameCtrl.text.isNotEmpty ? nameCtrl.text : 'Round $roundNum',
          });
          Navigator.pop(ctx); _loadRounds();
        }, child: const Text('Add')),
      ],
    )));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Event Rounds',
        showBack: true,
        actions: [
          CircleIconButton(
            icon: Icons.add_rounded,
            tooltip: 'Add Round',
            onTap: _addRound,
          ),
        ],
      ),
      body: _loading ? const LoadingView() : _rounds.isEmpty
          ? const EmptyView(icon: Icons.layers_outlined, title: 'No rounds created')
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _rounds.length,
              itemBuilder: (ctx, i) {
                final r = _rounds[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClayCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: p.subtle,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${r.roundNumber}',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.roundName,
                                  style: TextStyle(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700)),
                              Text('Status: ${r.status.label}',
                                  style: TextStyle(
                                      color: p.textSecondary, fontSize: 12)),
                            ],
                          ),
                        ),
                        StatusChip(
                          label: r.status.label,
                          color: r.status == RoundStatus.completed
                              ? p.greenFg
                              : r.status == RoundStatus.inProgress
                                  ? p.iosBlue
                                  : p.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        IosMoreButton(
                          size: 34,
                          tooltip: 'Round Actions',
                          quickSegmentsBuilder: (menuCtx) => RoundStatus.values
                              .map(
                                (s) => IosMenuQuickSegment(
                                  icon: s == RoundStatus.completed
                                      ? Icons.check_circle_outline_rounded
                                      : s == RoundStatus.inProgress
                                          ? Icons.play_circle_outline_rounded
                                          : Icons.schedule_rounded,
                                  tooltip: s.label,
                                  selected: s == r.status,
                                  onTap: () => _updateRoundStatus(r, s),
                                ),
                              )
                              .toList(),
                          actionsBuilder: (menuCtx) => [
                            IosMenuAction(
                              label: 'Edit Round',
                              subtitle: 'Rename or change round order',
                              icon: Icons.edit_outlined,
                              hasChevron: true,
                              onTap: () => _editRound(r),
                            ),
                            IosMenuAction(
                              label: 'Delete Round',
                              icon: Icons.delete_outline_rounded,
                              isDestructive: true,
                              onTap: () => _confirmDeleteRound(r),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
