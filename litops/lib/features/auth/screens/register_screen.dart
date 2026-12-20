import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_settings_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/utils/responsive.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with TickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.2, 1.0, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.1, 0.8, curve: Curves.easeOutCubic),
    ));
    _animationController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(authSettingsProvider);
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      AppToast.error(context, 'Passwords do not match!', title: 'Validation');
      return;
    }
    await ref.read(authStateProvider.notifier).signUp(
          _emailController.text.trim(),
          _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final authSettingsAsync = ref.watch(authSettingsProvider);
    final r = context.r;
    final p = context.palette;
    final registrationClosed = authSettingsAsync.maybeWhen(
      data: (settings) => !settings.registrationEnabled,
      orElse: () => false,
    );

    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        if (next.error == 'REGISTRATION_SUCCESS') {
          AppToast.success(
            context,
            'Registration successful! Please sign in.',
            title: 'Account created',
          );
          context.go('/login');
        } else {
          AppToast.error(context, next.error!, title: 'Registration failed');
        }
      }
    });

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: r.w(24), vertical: r.h(16)),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(height: r.h(12)),
                      // MCE Tag Box
                      Container(
                        width: r.w(48),
                        height: r.w(46),
                        decoration: BoxDecoration(
                          color: p.accentDark,
                          borderRadius: BorderRadius.circular(r.radius(14)),
                          boxShadow: p.cardShadow,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'MCE',
                          style: GoogleFonts.inter(
                            fontSize: r.sp(13),
                            fontWeight: FontWeight.w800,
                            color: p.accentDarkFg,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      SizedBox(height: r.h(14)),
                      Text(
                        'Create an account',
                        style: GoogleFonts.inter(
                          fontSize: r.sp(22),
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      SizedBox(height: r.h(4)),
                      Text(
                        'Join the fest operations',
                        style: GoogleFonts.inter(
                          fontSize: r.sp(12.5),
                          color: p.textSecondary,
                        ),
                      ),
                      SizedBox(height: r.h(28)),

                      if (registrationClosed) ...[
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(r.w(14)),
                          decoration: BoxDecoration(
                            color: p.redBg,
                            borderRadius: BorderRadius.circular(r.radius(14)),
                            border: Border.all(
                              color: p.redFg.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.person_off_outlined,
                                color: p.redFg,
                                size: r.icon(20),
                              ),
                              SizedBox(width: r.w(10)),
                              Expanded(
                                child: Text(
                                  'New account registration is currently closed. Please contact the club admin.',
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontSize: r.sp(12),
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: r.h(20)),
                      ],

                      // Email
                      ClayTextField(
                        controller: _emailController,
                        hintText: 'College email',
                        prefixIcon: const Icon(Icons.email_outlined),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Please enter your email' : null,
                      ),
                      SizedBox(height: r.h(12)),

                      // Password
                      ClayTextField(
                        controller: _passwordController,
                        hintText: '••••••••••',
                        obscureText: _obscurePassword,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: GestureDetector(
                          onTap: () => setState(() => _obscurePassword = !_obscurePassword),
                          child: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Please enter a password';
                          }
                          if (v.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: r.h(12)),

                      // Confirm Password
                      ClayTextField(
                        controller: _confirmPasswordController,
                        hintText: '••••••••••',
                        obscureText: _obscureConfirmPassword,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: GestureDetector(
                          onTap: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                          child: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Please confirm your password' : null,
                      ),

                      SizedBox(height: r.h(24)),

                      // Register Button
                      ClayButton(
                        onPressed: authState.isLoading || registrationClosed
                            ? null
                            : _handleRegister,
                        child: authState.isLoading
                            ? SizedBox(
                                height: r.w(18),
                                width: r.w(18),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    p.accentDarkFg,
                                  ),
                                ),
                              )
                            : const Text('Create Account'),
                      ),

                      SizedBox(height: r.h(20)),
                      // Info Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shield_outlined, color: p.textMuted, size: r.icon(11)),
                          SizedBox(width: r.w(4)),
                          Text(
                            'Secured by Supabase Auth',
                            style: GoogleFonts.inter(color: p.textMuted, fontSize: r.sp(11)),
                          ),
                        ],
                      ),

                      SizedBox(height: r.h(32)),
                      // Login link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Already have an account? ',
                            style: GoogleFonts.inter(
                              color: p.textSecondary,
                              fontSize: r.sp(13),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => context.go('/login'),
                            child: Text(
                              'Sign in',
                              style: GoogleFonts.inter(
                                color: p.iosBlue,
                                fontSize: r.sp(13),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: r.h(24)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}