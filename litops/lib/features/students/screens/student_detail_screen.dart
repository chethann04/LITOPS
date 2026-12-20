import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/enums/enums.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../auth/providers/auth_provider.dart';

import '../providers/student_providers.dart';
import '../../../core/models/models.dart';
import '../../admin/providers/admin_providers.dart';

class StudentDetailScreen extends ConsumerStatefulWidget {
  final String studentId;
  const StudentDetailScreen({super.key, required this.studentId});

  @override
  ConsumerState<StudentDetailScreen> createState() =>
      _StudentDetailScreenState();
}

class _StudentDetailScreenState extends ConsumerState<StudentDetailScreen> {
  bool _isSaving = false;
  bool _isDeleting = false;

  // Edit form controllers
  late TextEditingController _nameCtrl;
  late TextEditingController _usnCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _emailCtrl;
  late String _branch;
  late int _year;
  late String? _section;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _usnCtrl = TextEditingController();
    _phoneCtrl = TextEditingController();
    _emailCtrl = TextEditingController();
    _branch = 'CSE';
    _year = 1;
    _section = '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usnCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _initializeControllers(Student s) {
    _nameCtrl.text = s.name;
    _usnCtrl.text = s.usn;
    _phoneCtrl.text = s.phone ?? '';
    _emailCtrl.text = s.email ?? '';

    final inferredBranch = AppUtils.extractBranchFromUsn(s.usn);

    if (AppUtils.branches.contains(inferredBranch)) {
      _branch = inferredBranch;
    } else {
      _branch = AppUtils.mapUsnBranchToOfficial(s.branch);
    }
    _year = s.year;
    _section = s.section ?? '';
  }

  Future<void> _updateStudent(Student original) async {
    setState(() => _isSaving = true);
    try {
      await SupabaseConfig.client.from(SupabaseTables.studentMaster).update({
        'name': _nameCtrl.text.trim(),
        'usn': _usnCtrl.text.trim().toUpperCase(),
        'branch': _branch,
        'year': _year,
        'section': _section?.trim().isEmpty == true ? null : _section?.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', original.id);

      ref.invalidate(studentMasterListProvider);
      ref.invalidate(studentDetailsProvider(widget.studentId));

      if (mounted) {
        Navigator.pop(context); // Close dialog
        AppToast.success(context, 'Student details updated successfully!');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Failed to update student: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteStudent(Student s) async {
    setState(() => _isDeleting = true);
    try {
      await SupabaseConfig.client
          .from(SupabaseTables.studentMaster)
          .delete()
          .eq('id', s.id);

      ref.invalidate(studentMasterListProvider);
      ref.invalidate(registrationsListProvider);

      if (mounted) {
        AppToast.success(context, 'Student record deleted successfully.');
        context.pop(); // Go back to list screen
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Failed to delete student: $e');
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  void _showEditDialog(Student s, Responsive r) {
    _initializeControllers(s);
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: p.borderSoft)),
              title: Text(
                'Edit Student Details',
                style: GoogleFonts.inter(
                    color: p.textPrimary, fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: _nameCtrl,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                          labelText: 'Name',
                          labelStyle: TextStyle(color: p.textSecondary)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _usnCtrl,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                          labelText: 'USN',
                          labelStyle: TextStyle(color: p.textSecondary)),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _branch,
                      dropdownColor: p.card,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                          labelText: 'Branch',
                          labelStyle: TextStyle(color: p.textSecondary)),
                      items: AppUtils.branches
                          .map(
                              (b) => DropdownMenuItem(value: b, child: Text(b)))
                          .toList(),
                      onChanged: (v) => setDialogState(() => _branch = v!),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      initialValue: _year,
                      dropdownColor: p.card,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                          labelText: 'Year',
                          labelStyle: TextStyle(color: p.textSecondary)),
                      items: AppUtils.years
                          .map((y) => DropdownMenuItem(
                              value: y, child: Text('Year $y')))
                          .toList(),
                      onChanged: (v) => setDialogState(() => _year = v!),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneCtrl,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                          labelText: 'Phone',
                          labelStyle: TextStyle(color: p.textSecondary)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      style: TextStyle(color: p.textPrimary, fontSize: 14),
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                          labelText: 'Email',
                          labelStyle: TextStyle(color: p.textSecondary)),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel',
                      style: TextStyle(color: p.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: _isSaving ? null : () => _updateStudent(s),
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteConfirmation(Student s) {
    ConfirmDialog.show(
      context,
      title: 'Delete Student Record',
      message:
          'Are you sure you want to permanently delete this student record (${s.name})? This will also remove any event registrations for this student.',
      confirmText: 'Delete',
      confirmColor: Colors.redAccent,
      onConfirm: () => _deleteStudent(s),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentAsync = ref.watch(studentDetailsProvider(widget.studentId));
    final activeArchiveAsync = ref.watch(activeYearlyArchiveProvider);
    final roleConfig = ref.watch(roleConfigProvider);
    final r = Responsive(context);

    // Check if the current user is an authorized admin (Super Admin, DB Manager, or President)
    final bool isAuthorizedAdmin = roleConfig.canManageDatabase;

    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Student Details',
        showBack: true,
        actions: [
          if (studentAsync.valueOrNull != null)
            Builder(
              builder: (context) {
                final student = studentAsync.valueOrNull!;
                final activeArchive = activeArchiveAsync.value;
                final currentFestYear = activeArchive?.festYear ?? 2026;
                final currentAcadYear =
                    '${currentFestYear - 1}-${currentFestYear.toString().substring(2)}';
                final bool isHistorical =
                    student.academicYear != currentAcadYear;
                final bool canEdit = !isHistorical || isAuthorizedAdmin;
                return IosMoreButton(
                  tooltip: 'Student Actions',
                  quickSegmentsBuilder: (menuCtx) => [
                    IosMenuQuickSegment(
                      icon: Icons.copy_rounded,
                      tooltip: 'Copy USN',
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: student.usn));
                        if (context.mounted) {
                          AppToast.success(context, 'Copied ${student.usn}');
                        }
                      },
                    ),
                    if (canEdit)
                      IosMenuQuickSegment(
                        icon: Icons.edit_outlined,
                        tooltip: 'Edit',
                        onTap: () => _showEditDialog(student, r),
                      ),
                  ],
                  actionsBuilder: (menuCtx) => [
                    if (canEdit)
                      IosMenuAction(
                        label: 'Edit Student Details',
                        subtitle: 'Name, USN, branch, year & contact',
                        icon: Icons.edit_outlined,
                        hasChevron: true,
                        onTap: () => _showEditDialog(student, r),
                      ),
                    IosMenuAction(
                      label: 'Copy USN',
                      icon: Icons.badge_outlined,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: student.usn));
                        if (context.mounted) {
                          AppToast.success(context, 'Copied ${student.usn}');
                        }
                      },
                    ),
                    if (isAuthorizedAdmin)
                      IosMenuAction(
                        label: 'Delete Student',
                        icon: Icons.delete_outline_rounded,
                        isDestructive: true,
                        onTap: () => _showDeleteConfirmation(student),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
      body: studentAsync.when(
        data: (student) {
          if (student == null) {
            return Center(
                child: Text('Student record not found.',
                    style: TextStyle(color: p.redFg)));
          }

          final activeArchive = activeArchiveAsync.value;
          final currentFestYear = activeArchive?.festYear ?? 2026;
          final currentAcadYear =
              '${currentFestYear - 1}-${currentFestYear.toString().substring(2)}';

          // Fetch event registrations
          final regsAsync = ref.watch(studentRegistrationsProvider(student.id));

          // Determine edit/delete permission
          // Historical data is read-only unless user is an authorized administrator
          final bool isHistorical = student.academicYear != currentAcadYear;

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding:
                const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Warning Banner for Historical Data
                if (isHistorical) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: p.amberBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: p.amberFg.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: p.amberFg, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isAuthorizedAdmin
                                ? 'Historical imported record for Academic Year ${student.academicYear}. (Editable by Admin)'
                                : 'Read-only historical student record for Academic Year ${student.academicYear}.',
                            style: GoogleFonts.inter(
                                color: p.amberFg,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Student Profile Header Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(22),
                    border:
                        Border.all(color: p.borderSoft, width: 1),
                    boxShadow: p.cardShadow,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: p.blueBg,
                        child: Text(
                          student.name.isNotEmpty
                              ? student.name[0].toUpperCase()
                              : '?',
                          style: GoogleFonts.inter(
                            color: p.blueFg,
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name,
                              style: GoogleFonts.inter(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              student.usn,
                              style: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 8),
                            _buildStatusChip(
                                regsAsync.value?.isNotEmpty ?? false),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // General Information
                Text(
                  'Student Information',
                  style: GoogleFonts.inter(
                    color: p.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(22),
                    border:
                        Border.all(color: p.borderSoft, width: 1),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                        'Department/Branch',
                        AppUtils.branches.contains(
                                AppUtils.extractBranchFromUsn(student.usn))
                            ? AppUtils.extractBranchFromUsn(student.usn)
                            : AppUtils.mapUsnBranchToOfficial(student.branch),
                      ),
                      _buildDivider(),
                      _buildDetailRow('Study Year', 'Year ${student.year}'),
                      _buildDivider(),
                      _buildDetailRow(
                          'Academic Year', student.academicYear ?? 'N/A'),
                      _buildDivider(),
                      _buildDetailRow('Data Source',
                          isHistorical ? 'Historical' : 'Current Year'),
                      if (student.stream != null) ...[
                        _buildDivider(),
                        _buildDetailRow('Stream', student.stream!),
                      ],
                      if (student.gender != null) ...[
                        _buildDivider(),
                        _buildDetailRow('Gender', student.gender!),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Contact Details
                Text(
                  'Contact Details',
                  style: GoogleFonts.inter(
                    color: p.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(22),
                    border:
                        Border.all(color: p.borderSoft, width: 1),
                    boxShadow: p.cardShadow,
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                          'Mobile Number', student.phone ?? 'Not Available'),
                      _buildDivider(),
                      _buildDetailRow(
                          'Email Address', student.email ?? 'Not Available'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Event Registrations Section
                Text(
                  'Event Registrations',
                  style: GoogleFonts.inter(
                    color: p.textMuted,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                regsAsync.when(
                  data: (regs) {
                    if (regs.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: p.card,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: p.borderSoft, width: 1),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.event_busy_outlined,
                                color: p.textMuted, size: 36),
                            const SizedBox(height: 12),
                            Text(
                              'Not registered for any events this year.',
                              style: GoogleFonts.inter(
                                  color: p.textSecondary, fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: regs.length,
                      itemBuilder: (context, idx) {
                        final reg = regs[idx];
                        final eventMap =
                            reg['events'] as Map<String, dynamic>? ?? {};
                        final teamMap = reg['teams'] as Map<String, dynamic>?;

                        final eventName = eventMap['title'] ?? 'Unknown Event';
                        final eventCategory = eventMap['category'] ?? 'General';
                        final registeredAt = reg['registered_at'] != null
                            ? DateTime.parse(reg['registered_at'] as String)
                            : DateTime.now();
                        final method = reg['registration_method'] ?? 'manual';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.card,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                                color: p.borderSoft, width: 1),
                            boxShadow: p.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      eventName,
                                      style: GoogleFonts.inter(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  _buildCategoryChip(eventCategory),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _buildEventDetailItem('Registration Method',
                                  RegistrationMethod.fromString(method).label),
                              _buildEventDetailItem('Registration Timestamp',
                                  AppUtils.formatDateTime(registeredAt)),
                              if (teamMap != null)
                                _buildEventDetailItem('Team Name',
                                    teamMap['team_name'] ?? 'Registered Team')
                              else
                                _buildEventDetailItem(
                                    'Participation Type', 'Individual (Solo)'),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (e, _) => Center(
                      child: Text('Error loading registrations: $e',
                          style: TextStyle(color: p.redFg))),
                ),
              ],
            ),
          );
        },
        loading: () => const LoadingView(message: 'Loading student...'),
        error: (err, _) => ErrorView(
          message: 'Error loading student: $err',
          onRetry: () =>
              ref.invalidate(studentDetailsProvider(widget.studentId)),
        ),
      ),
      bottomNavigationBar: studentAsync.when(
        data: (student) {
          if (student == null) return const SizedBox.shrink();

          final activeArchive = activeArchiveAsync.value;
          final currentFestYear = activeArchive?.festYear ?? 2026;
          final currentAcadYear =
              '${currentFestYear - 1}-${currentFestYear.toString().substring(2)}';
          final bool isHistorical = student.academicYear != currentAcadYear;
          final bool canEdit = !isHistorical || isAuthorizedAdmin;

          if (!canEdit && !isAuthorizedAdmin) return const SizedBox.shrink();

          return Container(
            decoration: BoxDecoration(
              color: p.card,
              border:
                  Border(top: BorderSide(color: p.borderSoft, width: 1)),
            ),
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: context.r.bottomSpacing(extra: 12, forceNavbar: true),
            ),
            child: Row(
              children: [
                if (canEdit)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showEditDialog(student, r),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accentDark,
                        foregroundColor: p.accentDarkFg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Student',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                if (canEdit && isAuthorizedAdmin) const SizedBox(width: 12),
                if (isAuthorizedAdmin)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isDeleting
                          ? null
                          : () => _showDeleteConfirmation(student),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.redFg,
                        side: BorderSide(color: p.redFg),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: _isDeleting
                          ? SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: p.redFg))
                          : const Icon(Icons.delete_outline),
                      label: const Text('Delete Student',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
          );
        },
        loading: () => const SizedBox.shrink(),
        error: (_, __) => const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: GoogleFonts.inter(
                  color: p.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          Text(value,
              style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildEventDetailItem(String label, String value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: GoogleFonts.inter(
                  color: p.textSecondary, fontSize: 11.5)),
          Text(value,
              style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: context.palette.borderSoft, height: 1, thickness: 1);
  }

  Widget _buildStatusChip(bool isReg) {
    final p = context.palette;
    final fg = isReg ? p.greenFg : p.redFg;
    final bg = isReg ? p.greenBg : p.redBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: fg.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: fg,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isReg ? 'Registered' : 'Not Registered',
            style: GoogleFonts.inter(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String catValue) {
    final catColor = AppTheme.getCategoryColor(catValue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: catColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: catColor.withValues(alpha: 0.3)),
      ),
      child: Text(
        catValue.toUpperCase(),
        style: GoogleFonts.inter(
          color: catColor,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
