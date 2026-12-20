import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/utils/responsive.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late AnimationController _textController;

  late Animation<double> _logoScale;
  late Animation<double> _logoFade;
  late Animation<double> _textFade;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );

    _textController = AnimationController(
      duration: const Duration(milliseconds: 750),
      vsync: this,
    );

    _logoScale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: Curves.easeOutCubic,
      ),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );

    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _textController,
        curve: Curves.easeIn,
      ),
    );

    _runAnimations();
  }

  Future<void> _runAnimations() async {
    _logoController.forward();
    await Future.delayed(const Duration(milliseconds: 500));
    _textController.forward();

    await Future.delayed(const Duration(milliseconds: 1600));
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    if (!mounted) return;
    final authState = ref.read(authStateProvider);
    if (authState.isAuthenticated) {
      context.go('/dashboard');
    } else {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: r.w(24), vertical: r.h(24)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'MALNAD COLLEGE OF ENGINEERING',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: r.sp(10.5),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                    color: p.textMuted,
                  ),
                ),
              AnimatedBuilder(
                animation: _logoController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _logoFade.value,
                    child: Transform.scale(
                      scale: _logoScale.value,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Render logo directly on canvas with black background keyed out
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
                              width: r.w(120),
                              height: r.w(120),
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Text(
                                'LIT',
                                style: GoogleFonts.inter(
                                  fontSize: r.sp(28),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: r.h(18)),
                          Text(
                            'LITOPS',
                            style: GoogleFonts.inter(
                              fontSize: r.sp(28),
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: p.textPrimary,
                            ),
                          ),
                          SizedBox(height: r.h(6)),
                          Text(
                            'Enterprise Event Operations Platform\nfor The Literary Club',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: r.sp(12.5),
                              height: 1.45,
                              color: p.textSecondary,
                            ),
                          ),
                          SizedBox(height: r.h(22)),
                          ClayCard(
                            borderRadius: 999,
                            padding: EdgeInsets.symmetric(
                              horizontal: r.w(14),
                              vertical: r.h(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: p.greenFg,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: r.w(8)),
                                Text(
                                  'Restoring Supabase Session...',
                                  style: GoogleFonts.inter(
                                    fontSize: r.sp(11),
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              AnimatedBuilder(
                animation: _textController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _textFade.value,
                    child: Text(
                      'LITOPS · Flutter + Supabase · v2.4',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: r.sp(10.5),
                        color: p.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                },
              ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
