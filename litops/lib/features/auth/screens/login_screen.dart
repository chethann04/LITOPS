import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_settings_provider.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/utils/responsive.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _rememberMe = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.0, 1.0, curve: Curves.easeOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: LitOpsTokens.iosSpringCurve,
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
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final toastId = AppToast.startTask(
      context,
      'Verifying credentials...',
      title: 'Signing In',
      type: ToastType.loading,
    );
    await ref.read(authStateProvider.notifier).signIn(
          _emailController.text.trim(),
          _passwordController.text,
          rememberMe: _rememberMe,
        );
    final authState = ref.read(authStateProvider);
    if (authState.error != null) {
      AppToast.finishTask(
        toastId,
        authState.error!,
        title: 'Sign in failed',
        type: ToastType.failed,
        duration: const Duration(seconds: 4),
      );
    } else if (authState.isAuthenticated) {
      AppToast.finishTask(
        toastId,
        'Welcome back, ${authState.profile?.fullName ?? 'member'}',
        title: 'Signed In',
        type: ToastType.success,
        duration: const Duration(seconds: 2),
      );
    } else {
      AppToast.dismiss(toastId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final authSettingsAsync = ref.watch(authSettingsProvider);
    final r = context.r;
    final p = context.palette;

    final signInEnabled = authSettingsAsync.maybeWhen(
      data: (settings) => settings.signInEnabled,
      orElse: () => true,
    );
    final closedMessage = authSettingsAsync.maybeWhen(
      data: (settings) => settings.signInDisabledMessage,
      orElse: () => AuthSettings.defaultSignInDisabledMessage,
    );

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: r.w(20), vertical: r.h(20)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Form(
                    key: _formKey,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              ColorFiltered(
                                colorFilter: ColorFilter.matrix(
                                  Theme.of(context).brightness == Brightness.dark
                                      ? const <double>[
                                          0, 0, 0, 0, 245,
                                          0, 0, 0, 0, 245,
                                          0, 0, 0, 0, 247,
                                          1, 0, 0, 0, 0,
                                        ]
                                      : const <double>[
                                          0, 0, 0, 0, 17,
                                          0, 0, 0, 0, 17,
                                          0, 0, 0, 0, 20,
                                          1, 0, 0, 0, 0,
                                        ],
                                ),
                                child: Image.asset(
                                  'assets/images/logo.png',
                                  width: r.w(56),
                                  height: r.w(56),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Text(
                                    'LIT',
                                    style: GoogleFonts.inter(
                                      fontSize: r.sp(16),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                'THE LITERARY CLUB · MCE',
                                style: GoogleFonts.inter(
                                  fontSize: r.sp(10),
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                  color: p.textMuted,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: r.h(22)),
                          Text(
                            'Sign in to\nLITOPS',
                            style: GoogleFonts.inter(
                              fontSize: r.sp(28),
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              letterSpacing: -0.8,
                              color: p.textPrimary,
                            ),
                          ),
                          SizedBox(height: r.h(8)),
                          Text(
                            'Manage MCE Literary Club events, QR attendance, scoring & member rankings.',
                            style: GoogleFonts.inter(
                              fontSize: r.sp(12.5),
                              height: 1.45,
                              color: p.textSecondary,
                            ),
                          ),
                          SizedBox(height: r.h(22)),

                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _emailController,
                            builder: (context, value, _) {
                              final isSuperAdminLogin = value.text
                                      .trim()
                                      .toLowerCase() ==
                                  AuthNotifier.superAdminEmail.toLowerCase();
                              final signInClosed =
                                  !signInEnabled && !isSuperAdminLogin;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (signInClosed) ...[
                                    Container(
                                      width: double.infinity,
                                      padding: EdgeInsets.all(r.w(14)),
                                      decoration: BoxDecoration(
                                        color: p.redBg,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: p.redFg.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.lock_clock_rounded,
                                            color: p.redFg,
                                            size: r.icon(20),
                                          ),
                                          SizedBox(width: r.w(10)),
                                          Expanded(
                                            child: Text(
                                              closedMessage,
                                              style: GoogleFonts.inter(
                                                color: p.redFg,
                                                fontSize: r.sp(12),
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: r.h(16)),
                                  ],
                                  ClayCard(
                                    padding: const EdgeInsets.all(20),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Email Address',
                                          style: GoogleFonts.inter(
                                            fontSize: r.sp(11.5),
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        SizedBox(height: r.h(6)),
                                        ClayTextField(
                                          controller: _emailController,
                                          hintText: 'you@college.edu',
                                          prefixIcon: const Icon(
                                            Icons.mail_outline_rounded,
                                          ),
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.email,
                                            AutofillHints.username,
                                          ],
                                          validator: (v) {
                                            final trimmed = v?.trim() ?? '';
                                            if (trimmed.isEmpty) {
                                              return 'Please enter your email';
                                            }
                                            if (!trimmed.contains('@')) {
                                              return 'Please enter a valid email address';
                                            }
                                            return null;
                                          },
                                        ),
                                        SizedBox(height: r.h(14)),
                                        Text(
                                          'Password',
                                          style: GoogleFonts.inter(
                                            fontSize: r.sp(11.5),
                                            fontWeight: FontWeight.w600,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                        SizedBox(height: r.h(6)),
                                        ClayTextField(
                                          controller: _passwordController,
                                          hintText: '••••••••••',
                                          obscureText: _obscurePassword,
                                          prefixIcon: const Icon(
                                            Icons.lock_outline_rounded,
                                          ),
                                          textInputAction: TextInputAction.done,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          onFieldSubmitted: (_) {
                                            if (!authState.isLoading &&
                                                !signInClosed) {
                                              _handleLogin();
                                            }
                                          },
                                          suffixIcon: GestureDetector(
                                            onTap: () => setState(() =>
                                                _obscurePassword =
                                                    !_obscurePassword),
                                            child: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                            ),
                                          ),
                                          validator: (v) => v == null ||
                                                  v.isEmpty
                                              ? 'Please enter your password'
                                              : null,
                                        ),
                                        SizedBox(height: r.h(14)),
                                        Wrap(
                                          alignment:
                                              WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 12,
                                          runSpacing: 8,
                                          children: [
                                            GestureDetector(
                                              onTap: () => setState(() =>
                                                  _rememberMe = !_rememberMe),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 18,
                                                    height: 18,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              5),
                                                      border: Border.all(
                                                        color: _rememberMe
                                                            ? p.accentDark
                                                            : p.borderStrong,
                                                        width: 1.5,
                                                      ),
                                                      color: _rememberMe
                                                          ? p.accentDark
                                                          : Colors.transparent,
                                                    ),
                                                    child: _rememberMe
                                                        ? Icon(
                                                            Icons.check,
                                                            size: 12,
                                                            color:
                                                                p.accentDarkFg,
                                                          )
                                                        : null,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    'Remember me',
                                                    style: GoogleFonts.inter(
                                                      color: p.textSecondary,
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            GestureDetector(
                                              onTap: () => context
                                                  .go('/forgot-password'),
                                              child: Text(
                                                'Forgot password?',
                                                style: GoogleFonts.inter(
                                                  color: p.iosBlue,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        SizedBox(height: r.h(18)),
                                        ClayButton(
                                          width: double.infinity,
                                          onPressed: authState.isLoading ||
                                                  signInClosed
                                              ? null
                                              : _handleLogin,
                                          child: authState.isLoading
                                              ? SizedBox(
                                                  height: r.w(18),
                                                  width: r.w(18),
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                                Color>(
                                                            p.textMuted),
                                                  ),
                                                )
                                              : const Text('Sign In'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),

                          SizedBox(height: r.h(18)),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                color: p.textMuted,
                                size: r.icon(12),
                              ),
                              SizedBox(width: r.w(5)),
                              Flexible(
                                child: Text(
                                  'Role-based access · secured by Supabase Auth',
                                  style: GoogleFonts.inter(
                                    color: p.textMuted,
                                    fontSize: r.sp(10.5),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          SizedBox(height: r.h(20)),
                          Divider(height: 1, color: p.borderSoft),
                          SizedBox(height: r.h(14)),

                          authSettingsAsync.maybeWhen(
                            data: (settings) {
                              if (!settings.registrationEnabled) {
                                return Center(
                                  child: Text(
                                    'Registration currently closed by Admin',
                                    style: GoogleFonts.inter(
                                      color: p.amberFg,
                                      fontSize: r.sp(12),
                                    ),
                                  ),
                                );
                              }
                              return _buildRegisterRow(context, p, r);
                            },
                            orElse: () => _buildRegisterRow(context, p, r),
                          ),
                          SizedBox(height: r.h(12)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterRow(
    BuildContext context,
    LitOpsPalette p,
    Responsive r,
  ) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'New club member? ',
          style: GoogleFonts.inter(
            color: p.textSecondary,
            fontSize: 13,
          ),
        ),
        GestureDetector(
          onTap: () => context.go('/register'),
          child: Text(
            'Register',
            style: GoogleFonts.inter(
              color: p.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ],
    );
  }
}
