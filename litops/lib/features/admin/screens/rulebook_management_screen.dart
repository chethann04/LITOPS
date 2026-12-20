import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import '../../../core/models/models.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/screens/dashboard_screen.dart';

final rulebookUploaderEmailProvider = FutureProvider.family<String?, String>((ref, userId) async {
  final data = await SupabaseConfig.client
      .from(SupabaseTables.profiles)
      .select('email')
      .eq('id', userId)
      .maybeSingle();
  return data?['email'] as String?;
});

class RulebookManagementScreen extends ConsumerStatefulWidget {
  const RulebookManagementScreen({super.key});

  @override
  ConsumerState<RulebookManagementScreen> createState() => _RulebookManagementScreenState();
}

class _RulebookManagementScreenState extends ConsumerState<RulebookManagementScreen> {
  bool _isUploading = false;

  Future<void> _uploadRulebook() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final fileSizeMB = file.size / (1024 * 1024);

      // 1. Hard limit check (200MB bucket limit)
      if (fileSizeMB > 200.0) {
        if (mounted) {
          final p = context.palette;
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: p.card,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
              title: Text('File Too Large', style: GoogleFonts.inter(color: p.redFg, fontWeight: FontWeight.w700)),
              content: Text(
                'This PDF is ${fileSizeMB.toStringAsFixed(1)}MB. The maximum size limit configured for rulebooks is 200MB. Please compress the file and try again.',
                style: GoogleFonts.inter(color: p.textSecondary),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('OK', style: GoogleFonts.inter(color: p.iosBlue, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          );
        }
        return;
      }

      // 2. Free Tier soft warning (50MB)
      if (fileSizeMB > 50.0) {
        final p = context.palette;
        final bool? proceed = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: p.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
            title: Text('Large File Warning', style: GoogleFonts.inter(color: p.amberFg, fontWeight: FontWeight.w700)),
            content: Text(
              'This PDF is ${fileSizeMB.toStringAsFixed(1)}MB.\n\n'
              'Note: Supabase Free Tier projects have a strict upload limit of 50MB per file. '
              'If your project is on the Free Tier, this upload will fail with a "Payload Too Large" error.\n\n'
              'If you have upgraded to the Pro Plan, you can proceed. Otherwise, please compress the PDF to under 50MB.',
              style: GoogleFonts.inter(color: p.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel', style: GoogleFonts.inter(color: p.textSecondary, fontWeight: FontWeight.w600)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: p.amberFg, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(context, true),
                child: Text('Upload Anyway', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );

        if (proceed != true) return;
      }

      setState(() => _isUploading = true);

      final profile = ref.read(currentProfileProvider);
      if (profile == null) throw Exception('No active user session.');

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'rulebook_$timestamp.pdf';

      // 3. Upload to Storage using the most memory-efficient method
      if (!kIsWeb && file.path != null) {
        // Stream the file directly from disk to prevent memory issues for large PDFs (e.g. 84MB)
        await SupabaseConfig.client.storage
            .from('rulebooks')
            .upload(
              fileName,
              File(file.path!),
              fileOptions: const supabase.FileOptions(
                contentType: 'application/pdf',
                upsert: true,
              ),
            );
      } else {
        // Fallback for Web or byte-only scenarios
        final fileBytes = file.bytes;
        if (fileBytes == null) {
          throw Exception('Could not read file bytes.');
        }
        await SupabaseConfig.client.storage
            .from('rulebooks')
            .uploadBinary(
              fileName,
              fileBytes,
              fileOptions: const supabase.FileOptions(
                contentType: 'application/pdf',
                upsert: true,
              ),
            );
      }

      // 2. Get Public URL
      final publicUrl = SupabaseConfig.client.storage
          .from('rulebooks')
          .getPublicUrl(fileName);

      // 3. Insert into Database Table
      await SupabaseConfig.client.from('rulebook').insert({
        'file_url': publicUrl,
        'uploaded_by': profile.id,
      });

      // 4. Delete Old Files in the Storage Bucket
      try {
        final List<supabase.FileObject> files = await SupabaseConfig.client.storage.from('rulebooks').list();
        final filesToDelete = files
            .map((f) => f.name)
            .where((name) => name != fileName)
            .toList();

        if (filesToDelete.isNotEmpty) {
          await SupabaseConfig.client.storage.from('rulebooks').remove(filesToDelete);
        }
      } catch (e) {
        debugPrint('Old files cleanup warning: $e');
      }

      if (mounted) {
        AppToast.success(context, 'Rulebook uploaded successfully!');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Upload failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _deleteRulebook(Rulebook rulebook) async {
    setState(() => _isUploading = true);
    try {
      // 1. Clear database metadata
      await SupabaseConfig.client.from('rulebook').delete().eq('id', rulebook.id);

      // 2. Delete all files in the bucket
      final List<supabase.FileObject> files = await SupabaseConfig.client.storage.from('rulebooks').list();
      if (files.isNotEmpty) {
        final fileNames = files.map((f) => f.name).toList();
        await SupabaseConfig.client.storage.from('rulebooks').remove(fileNames);
      }

      if (mounted) {
        AppToast.success(context, 'Rulebook deleted successfully.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Delete failed: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rulebookAsync = ref.watch(rulebookStreamProvider);
    final p = context.palette;

    return Scaffold(
      appBar: LitLifeAppBar(
        title: 'Fest Rulebook Management',
        showBack: true,
      ),
      backgroundColor: p.canvas,
      body: Padding(
        padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0, bottom: 130.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClayCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active Rulebook',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Admins can upload a single active PDF rulebook for the fest. Uploading a new PDF will overwrite and replace the previous one.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: rulebookAsync.when(
                data: (rulebook) {
                  if (rulebook == null) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.picture_as_pdf_outlined, size: 64, color: p.textMuted.withValues(alpha: 0.4)),
                          const SizedBox(height: 16),
                          Text(
                            'No active rulebook found',
                            style: GoogleFonts.inter(color: p.textSecondary, fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Upload a PDF to get started',
                            style: GoogleFonts.inter(color: p.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    );
                  }

                  final uploaderEmailAsync = rulebook.uploadedBy != null
                      ? ref.watch(rulebookUploaderEmailProvider(rulebook.uploadedBy!))
                      : const AsyncValue<String?>.data(null);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: p.greenBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.greenFg.withValues(alpha: 0.35), width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.picture_as_pdf_rounded, color: p.greenFg, size: 28),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Active Rulebook PDF',
                                    style: GoogleFonts.inter(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Divider(height: 24, color: p.borderSoft),
                            _buildInfoRow('Uploaded At', DateFormat('MMM dd, yyyy  h:mm a').format(rulebook.uploadedAt)),
                            const SizedBox(height: 8),
                            _buildInfoRow(
                              'Uploaded By',
                              uploaderEmailAsync.when(
                                data: (email) => email ?? 'Unknown',
                                loading: () => 'Loading...',
                                error: (_, __) => 'Error',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: p.redBg,
                          foregroundColor: p.redFg,
                          elevation: 0,
                          side: BorderSide(color: p.redFg.withValues(alpha: 0.4), width: 1),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _isUploading ? null : () => _deleteRulebook(rulebook),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: Text('Remove Active Rulebook', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  );
                },
                loading: () => Center(child: CircularProgressIndicator(color: p.iosBlue)),
                error: (e, _) => Center(
                  child: Text(
                    'Error: $e',
                    style: GoogleFonts.inter(color: p.redFg),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ClayButton(
              height: 52,
              onPressed: _isUploading ? null : _uploadRulebook,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isUploading)
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  else
                    const Icon(Icons.upload_file_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Text(
                    _isUploading ? 'Uploading...' : 'Upload New Rulebook (PDF)',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 11, color: p.textMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(value, style: GoogleFonts.inter(fontSize: 13.5, color: p.textPrimary, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
