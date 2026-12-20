import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';

class AddStudentScreen extends ConsumerStatefulWidget {
  const AddStudentScreen({super.key});
  @override
  ConsumerState<AddStudentScreen> createState() => _AddStudentScreenState();
}

class _AddStudentScreenState extends ConsumerState<AddStudentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usnCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  String _branch = 'CSE';
  int _year = 1;
  String _section = 'A';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _usnCtrl.addListener(_onUsnChanged);
  }

  /// Pre-fills branch and year dropdowns based on the typed USN.
  /// This is a UI CONVENIENCE ONLY — the user can change the dropdown values
  /// before saving. The USN itself is stored exactly as typed (uppercased + trimmed).
  /// The admission year embedded in the USN (e.g., '22' in 4MC22CS001) is NEVER modified.
  void _onUsnChanged() {
    final usn = _usnCtrl.text.trim().toUpperCase();
    final inferredBranch = AppUtils.extractBranchFromUsn(usn);
    final inferredYear = AppUtils.inferCurrentStudyYearFromUsn(usn);
    if (AppUtils.branches.contains(inferredBranch)) {
      setState(() => _branch = inferredBranch);
    }
    if (inferredYear != null) {
      setState(() => _year = inferredYear);
    }
  }

  @override
  void dispose() {
    _usnCtrl.removeListener(_onUsnChanged);
    _usnCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await SupabaseConfig.client.from(SupabaseTables.studentMaster).insert({
        'usn': _usnCtrl.text.trim().toUpperCase(),
        'name': _nameCtrl.text.trim(),
        'branch': _branch,
        'year': _year,
        'section': _section,
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'status': 'active',
      });
      if (mounted) {
        AppToast.success(context, 'Student added');
        context.pop();
      }
    } catch (e) {
      if (mounted) AppToast.error(context, 'Error: $e');
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = context.r;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          children: [
            IosFormHeader(
              title: 'Add Student',
              onCancel: () => context.pop(),
              onConfirm: _saving ? null : _save,
              isSaving: _saving,
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                      r.w(16), r.h(8), r.w(16), r.listBottomPadding),
                  children: [
                    IosGroupedSection(
                      title: 'STUDENT IDENTITY',
                      dividerIndent: 16,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: TextFormField(
                            controller: _usnCtrl,
                            textCapitalization: TextCapitalization.characters,
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'USN *',
                              hintText: 'e.g. 4MC22CS001',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                              hintStyle: GoogleFonts.inter(color: p.textMuted),
                            ),
                            validator: (v) =>
                                v == null || v.isEmpty ? 'Required' : null,
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: TextFormField(
                            controller: _nameCtrl,
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Name *',
                              hintText: 'Enter student name',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                              hintStyle: GoogleFonts.inter(color: p.textMuted),
                            ),
                            validator: (v) =>
                                v == null || v.isEmpty ? 'Required' : null,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: r.h(18)),
                    IosGroupedSection(
                      title: 'ACADEMICS',
                      dividerIndent: 16,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: DropdownButtonFormField<String>(
                            initialValue: _branch,
                            dropdownColor: p.card,
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Branch',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                            ),
                            items: AppUtils.branches
                                .map((b) => DropdownMenuItem(
                                    value: b, child: Text(b)))
                                .toList(),
                            onChanged: (v) => setState(() => _branch = v!),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: DropdownButtonFormField<int>(
                            initialValue: _year,
                            dropdownColor: p.card,
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Year',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                            ),
                            items: AppUtils.years
                                .map((y) => DropdownMenuItem(
                                    value: y, child: Text('Year $y')))
                                .toList(),
                            onChanged: (v) => setState(() => _year = v!),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: TextFormField(
                            initialValue: _section,
                            textCapitalization: TextCapitalization.characters,
                            style: GoogleFonts.inter(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Section',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                            ),
                            onChanged: (v) => _section = v,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: r.h(18)),
                    IosGroupedSection(
                      title: 'CONTACT (OPTIONAL)',
                      dividerIndent: 16,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: GoogleFonts.inter(color: p.textPrimary),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Phone',
                              hintText: 'Mobile number',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                              hintStyle: GoogleFonts.inter(color: p.textMuted),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: r.w(16), vertical: r.h(4)),
                          child: TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            style: GoogleFonts.inter(color: p.textPrimary),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              labelText: 'Email',
                              hintText: 'student@mcehassan.ac.in',
                              labelStyle: GoogleFonts.inter(
                                color: p.textSecondary,
                                fontSize: r.sp(13),
                              ),
                              hintStyle: GoogleFonts.inter(color: p.textMuted),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: r.h(24)),
                    ClayButton(
                      onPressed: _saving ? null : _save,
                      height: r.h(52),
                      borderRadius: 26,
                      child: _saving
                          ? SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.accentDarkFg,
                              ),
                            )
                          : Text(
                              'Add Student',
                              style: GoogleFonts.inter(
                                color: p.accentDarkFg,
                                fontWeight: FontWeight.w700,
                                fontSize: r.sp(15),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
