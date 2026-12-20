import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/router.dart';
import 'core/theme/litops_tokens.dart';
import 'core/theme/theme.dart';
import 'core/widgets/top_notification.dart';
import 'features/auth/providers/auth_provider.dart';

/// Global iOS-native scroll behavior with spring bounce physics and zero Android stretch/glow.
class LitIosScrollBehavior extends MaterialScrollBehavior {
  const LitIosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }

  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }

  @override
  Widget buildScrollbar(
      BuildContext context, Widget child, ScrollableDetails details) {
    return CupertinoScrollbar(
      controller: details.controller,
      child: child,
    );
  }
}

class LitLifeApp extends ConsumerWidget {
  const LitLifeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    LitThemeState.isDark = isDark;

    // Root-level auth listener (never disposed during navigation) so any
    // "Signing In / Verifying credentials..." pill is ALWAYS cleared on login.
    ref.listen<AuthState>(authStateProvider, (prev, next) {
      if (next.isAuthenticated && prev?.isAuthenticated != true) {
        NotificationsNotifier.clearActiveGlobal();
        AppToast.success(
          null,
          'Welcome back, ${next.profile?.fullName ?? 'member'}',
          title: 'Signed In',
          duration: const Duration(seconds: 2),
        );
      } else if (next.error != null && next.error != prev?.error && !next.isLoading) {
        NotificationsNotifier.clearActiveGlobal();
      }
    });

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: LitOpsTokens.canvasDark,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: LitOpsTokens.canvasLight,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      child: MaterialApp.router(
        title: 'LITOPS',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const LitIosScrollBehavior(),
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        themeAnimationDuration: const Duration(milliseconds: 300),
        themeAnimationCurve: LitOpsTokens.iosSpringCurve,
        routerConfig: router,
        builder: (context, child) {
          return Stack(
            children: [
              child!,
              const TopNotificationWidget(),
            ],
          );
        },
      ),
    );
  }
}
