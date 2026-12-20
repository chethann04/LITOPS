import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../providers/admin_providers.dart';
import '../../auth/providers/auth_provider.dart';

class YearlyDatabaseScreen extends ConsumerStatefulWidget {
  const YearlyDatabaseScreen({super.key});

  @override
  ConsumerState<YearlyDatabaseScreen> createState() => _YearlyDatabaseScreenState();
}

class _YearlyDatabaseScreenState extends ConsumerState<YearlyDatabaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _yearCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _yearCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final archivesAsync = ref.watch(yearlyArchivesProvider);

    final p = context.palette;

    return Scaffold(
      appBar: const LitLifeAppBar(title: 'Yearly Fest Databases', showBack: true),
      backgroundColor: p.canvas,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Header Info Card
            _buildInfoCard(),
            const SizedBox(height: 20),

            // Archives List Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Archived Fests',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showAddYearDialog(context),
                  icon: Icon(Icons.archive_outlined, color: p.greenFg, size: 18),
                  label: Text('Archive New Year', style: TextStyle(color: p.greenFg, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // List of Year Archives
            Expanded(
              child: archivesAsync.when(
                data: (archives) {
                  if (archives.isEmpty) {
                    return const EmptyView(
                      icon: Icons.auto_delete_outlined,
                      title: 'No historical years archived',
                      subtitle: 'Add a new segment or perform a CSV import to start storing records.',
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: archives.length,
                    itemBuilder: (context, index) {
                      final archive = archives[index];
                      return _buildArchiveCard(archive, archives.length);
                    },
                  );
                },
                loading: () => const LoadingView(message: 'Retrieving yearly databases...'),
                error: (e, _) => ErrorView(
                  message: 'Failed to load archives: $e',
                  onRetry: () => ref.invalidate(yearlyArchivesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.blueBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.iosBlue.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: p.iosBlue, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Storage Constraints Enforced',
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'To control database costs, LitOps retains a maximum of 4 years of historical archives. '
                  'Attempting to add a 5th year will trigger a system protection limit.',
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArchiveCard(YearlyArchive archive, int totalArchives) {
    final p = context.palette;
    final formattedDate = DateFormat('MMMM d, yyyy').format(archive.createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.borderSoft,
          width: 1,
        ),
        boxShadow: p.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: p.blueBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.iosBlue.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        archive.festYear.toString(),
                        style: GoogleFonts.inter(
                          color: p.blueFg,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          archive.festName,
                          style: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Created on $formattedDate',
                          style: GoogleFonts.inter(
                            color: p.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.delete_forever_rounded, color: p.redFg),
                  onPressed: () => _confirmDeleteArchive(archive),
                  tooltip: 'Delete Year',
                ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(color: p.borderSoft, height: 1),
            const SizedBox(height: 16),

            // Statistics Grid inside card
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildStatItem('Registrations', archive.totalRegistrations.toString()),
                _buildStatItem('Participants', archive.totalParticipants.toString()),
                _buildStatItem('Attendance', archive.totalAttendance.toString()),
                _buildStatItem('Events', archive.totalEvents.toString()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: GoogleFonts.inter(
            color: p.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.inter(
            color: p.textMuted,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  void _showAddYearDialog(BuildContext context) {
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: p.borderSoft)),
          title: Text(
            'Archive Year',
            style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w800),
          ),
          content: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _yearCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(color: p.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Fest Year',
                    labelStyle: TextStyle(color: p.textSecondary),
                    filled: true,
                    fillColor: p.subtle,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Enter year';
                    final y = int.tryParse(v);
                    if (y == null || y < 2020 || y > 2099) return 'Enter valid year (2020-2099)';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameCtrl,
                  style: TextStyle(color: p.textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Fest Name',
                    labelStyle: TextStyle(color: p.textSecondary),
                    filled: true,
                    fillColor: p.subtle,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Enter name' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
            ),
            StatefulBuilder(
              builder: (context, setBtnState) {
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.accentDark,
                    foregroundColor: p.accentDarkFg,
                    elevation: 0,
                  ),
                  onPressed: _isSaving
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) return;
                          setBtnState(() => _isSaving = true);
                          final toastId = AppToast.startTask(
                            context,
                            'Saving ${_nameCtrl.text.trim()}...',
                            title: 'Archiving Year',
                            type: ToastType.processing,
                          );
                          try {
                            final user = ref.read(currentProfileProvider);
                            final createdBy = user?.id ?? '';

                            await ref.read(adminControllerProvider).createYearlyArchive(
                                  year: int.parse(_yearCtrl.text),
                                  festName: _nameCtrl.text.trim(),
                                  createdBy: createdBy,
                                );

                            Navigator.pop(context);
                            _yearCtrl.clear();
                            _nameCtrl.clear();
                            AppToast.finishTask(
                              toastId,
                              'Year archived successfully',
                              title: 'Archived',
                              type: ToastType.success,
                            );
                          } catch (e) {
                            String errMessage = e.toString();
                            if (errMessage.contains('Maximum storage limit reached')) {
                              AppToast.dismiss(toastId);
                              _showLimitWarningDialog();
                            } else {
                              AppToast.finishTask(
                                toastId,
                                'Failed to archive: $e',
                                title: 'Archive Failed',
                                type: ToastType.failed,
                                duration: const Duration(seconds: 4),
                              );
                            }
                          } finally {
                            setBtnState(() => _isSaving = false);
                          }
                        },
                  child: _isSaving
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Archive'),
                );
              },
            ),
          ],
        );
      },
    );
  }

  void _showLimitWarningDialog() {
    // Dismiss previous dialog first if needed, but since exception occurred during submission, the dialog is already closed or we pop it.
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: p.borderSoft)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: p.amberFg),
              const SizedBox(width: 10),
              Text(
                'Storage Limit Reached',
                style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ],
          ),
          content: Text(
            'Maximum storage limit reached (4 years). Please delete the oldest fest database before archiving a new year.',
            style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Acknowledge', style: TextStyle(color: p.iosBlue, fontWeight: FontWeight.w700)),
            ),
          ],
        );
      },
    );
  }

  void _confirmDeleteArchive(YearlyArchive archive) {
    ConfirmDialog.show(
      context,
      title: 'Delete Yearly Database',
      message: 'Are you sure you want to permanently delete the database for '
          '${archive.festName} (${archive.festYear})?\n\n'
          'This will also remove all associated student records from the '
          'student database that are not referenced by other years.\n\n'
          'This action CANNOT be undone.',
      confirmText: 'Delete',
      confirmColor: Colors.redAccent,
      onConfirm: () async {
        try {
          await ref.read(adminControllerProvider).deleteYearlyArchive(
                archive.id,
                archive.festYear,
              );
          if (context.mounted) {
            AppToast.success(
              context,
              'Yearly database and associated student records deleted successfully',
            );
          }
        } catch (e) {
          if (context.mounted) {
            AppToast.error(context, 'Failed to delete yearly database: $e');
          }
        }
      },
    );
  }
}
