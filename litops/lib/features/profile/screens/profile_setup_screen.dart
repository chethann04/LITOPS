import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _isSaving = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    ));
    _animController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final profile = ref.read(currentProfileProvider);
      if (profile != null) {
        _nameController.text = profile.fullName;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    debugPrint('--- _saveProfile called ---');
    final isFormValid = _formKey.currentState!.validate();
    if (!isFormValid) {
      AppToast.error(context, 'Please fill in all required fields correctly');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = SupabaseConfig.client.auth.currentUser;
      if (user == null) {
        throw Exception('No user session');
      }

      final profileData = <String, dynamic>{
        'id': user.id,
        'email': user.email,
        'full_name': _nameController.text.trim(),
        'profile_completed': true,
        'profile_status': 'pending_review',
      };

      debugPrint('--- SAVE PROFILE CLICKED ---');
      debugPrint('Update payload: $profileData');

      // Insert or update the profile
      await SupabaseConfig.client
          .from(SupabaseTables.profiles)
          .upsert(profileData, onConflict: 'id');

      // Refresh the profile
      await ref.read(authStateProvider.notifier).refreshProfile();

      if (mounted) {
        AppToast.success(context, 'Profile saved! Waiting for admin approval.');
        // Navigate to dashboard
        context.go('/dashboard');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Failed to save profile: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final user = SupabaseConfig.client.auth.currentUser;
    final r = context.r;
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: SlideTransition(
              position: _slideAnim,
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: r.w(24), vertical: r.h(16)),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    children: [
                      // ── HEADER ──
                      SizedBox(height: r.h(8)),
                      Container(
                        padding: r.pageInsets,
                        decoration: BoxDecoration(
                          color: p.blueBg,
                          borderRadius: BorderRadius.circular(r.radius(30)),
                          border: Border.all(
                            color: p.iosBlue.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_note_rounded, color: p.iosBlue, size: r.icon(18)),
                            SizedBox(width: r.w(8)),
                            Text(
                              'Profile Setup',
                              style: GoogleFonts.inter(
                                color: p.blueFg,
                                fontSize: r.sp(13),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: r.h(20)),
                      Text(
                        'Complete Your Profile',
                        style: GoogleFonts.inter(
                          fontSize: r.sp(26),
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      SizedBox(height: r.h(6)),
                      Text(
                        'Set up your identity',
                        style: GoogleFonts.inter(
                          fontSize: r.sp(14),
                          color: p.textSecondary,
                        ),
                      ),
                      SizedBox(height: r.h(32)),

                      // ── PERSONAL DETAILS ──
                      _buildSection(
                        context,
                        title: 'Personal Details',
                        icon: Icons.badge_outlined,
                        child: Column(
                          children: [
                            // Full Name
                            ClayTextField(
                              controller: _nameController,
                              hintText: 'Enter your full name',
                              prefixIcon: const Icon(Icons.person_outline_rounded),
                              validator: (v) =>
                                  v == null || v.trim().isEmpty ? 'Enter your full name' : null,
                            ),
                            SizedBox(height: r.h(14)),
                            // Email (Read-only)
                            _buildReadOnlyField(
                              context,
                              label: 'Email',
                              icon: Icons.email_outlined,
                              value: user?.email ?? '',
                            ),
                            SizedBox(height: r.h(14)),
                            // User ID (Read-only)
                            _buildReadOnlyField(
                              context,
                              label: 'User ID',
                              icon: Icons.key_outlined,
                              value: user?.id ?? '',
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: r.h(32)),

                      // ── SAVE BUTTON ──
                      ClayButton(
                        onPressed: authState.isLoading || _isSaving ? null : _saveProfile,
                        child: authState.isLoading || _isSaving
                            ? SizedBox(
                                height: r.w(22),
                                width: r.w(22),
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : const Text('Save Profile'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    final r = context.r;
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: p.textMuted, size: r.icon(18)),
            SizedBox(width: r.w(8)),
            Text(
              title,
              style: GoogleFonts.inter(
                color: p.textMuted,
                fontSize: r.sp(13),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SizedBox(height: r.h(12)),
        child,
      ],
    );
  }

  Widget _buildReadOnlyField(
    BuildContext context, {
    required String label,
    required IconData icon,
    required String value,
  }) {
    final r = context.r;
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: r.w(16), vertical: r.h(16)),
      decoration: BoxDecoration(
        color: p.subtle,
        borderRadius: BorderRadius.circular(r.radius(14)),
        border: Border.all(
          color: p.borderSoft,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: p.textMuted, size: r.icon(18)),
              SizedBox(width: r.w(8)),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: p.textMuted,
                  fontSize: r.sp(12),
                ),
              ),
            ],
          ),
          SizedBox(height: r.h(6)),
          Text(
            value,
            style: GoogleFonts.inter(
              color: p.textPrimary,
              fontSize: r.sp(15),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}