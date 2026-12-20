import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/models.dart';
import '../theme/litops_tokens.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/events/screens/event_detail_screen.dart';
import '../../features/events/screens/create_event_screen.dart';
import '../../features/students/screens/student_list_screen.dart';
import '../../features/students/screens/student_detail_screen.dart';
import '../../features/students/screens/add_student_screen.dart';

import '../../features/students/screens/database_management_screen.dart';
import '../../features/registration/screens/registration_screen.dart';
import '../../features/attendance/screens/attendance_screen.dart';
import '../../features/attendance/screens/attendance_scan_screen.dart';
import '../../features/assignments/screens/assignment_screen.dart';
import '../../features/command_center/screens/command_center_screen.dart';
import '../../features/results/screens/results_screen.dart';
import '../../features/results/screens/score_entry_screen.dart';
import '../../features/rounds/screens/rounds_screen.dart';
import '../../features/certificates/screens/certificates_screen.dart';
import '../../features/certificates/screens/verify_certificate_screen.dart';
import '../../features/feedback/screens/feedback_screen.dart';
import '../../features/reports/screens/report_screen.dart';
import '../../features/appeals/screens/appeals_screen.dart';
import '../../features/analytics/screens/analytics_screen.dart';
import '../../features/sarvottam/screens/leaderboard_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/profile_setup_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/waiting_list/screens/waiting_list_screen.dart';
import '../../features/events/screens/registered_participants_screen.dart';
import '../../features/shell/screens/app_shell.dart';

// Enterprise Extension Screens
import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/screens/member_management_screen.dart';
import '../../features/admin/screens/pending_profiles_screen.dart';
import '../../features/admin/screens/points_management_screen.dart';
import '../../features/admin/screens/yearly_database_screen.dart';
import '../../features/admin/screens/historical_import_screen.dart';
import '../../features/admin/screens/audit_dashboard_screen.dart';
import '../../features/search/screens/global_search_screen.dart';
import '../../features/scheduling/screens/event_scheduling_screen.dart';
import '../../features/admin/screens/rulebook_management_screen.dart';
import '../../features/admin/screens/auth_control_screen.dart';
import '../../features/admin/screens/dashboard_visibility_screen.dart';
import '../../features/admin/providers/visibility_settings_provider.dart';
import '../../features/dashboard/screens/rulebook_viewer_screen.dart';

bool debugBypassIncompleteCheck = false;

/// Standard native iOS horizontal push/swipe-back route transition.
Page<void> _iosPushPage(GoRouterState state, Widget child) {
  return CupertinoPage<void>(
    key: state.pageKey,
    child: child,
  );
}

/// Smooth iOS bottom-dock tab cross-fade + vertical settle + subtle scale.
Page<void> _iosTabPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: LitOpsTokens.iosSpringCurve,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.975, end: 1.0).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Native iOS modal sheet presentation sliding cleanly up from bottom with scale settle.
Page<void> _iosModalPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    fullscreenDialog: true,
    child: child,
    transitionDuration: LitOpsTokens.iosSheetDuration,
    reverseTransitionDuration: const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final slideCurved = CurvedAnimation(
        parent: animation,
        curve: LitOpsTokens.iosSpringCurve,
        reverseCurve: Curves.easeInCubic,
      );
      final fadeCurved = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.22),
          end: Offset.zero,
        ).animate(slideCurved),
        child: FadeTransition(
          opacity: fadeCurved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(slideCurved),
            child: child,
          ),
        ),
      );
    },
  );
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    errorBuilder: (context, state) => Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text('Page Not Found', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 8),
            Text(state.error?.message ?? 'Unknown route', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                final authState = ref.read(authStateProvider);
                context.go(authState.isAuthenticated ? '/dashboard' : '/login');
              },
              child: Text(ref.read(authStateProvider).isAuthenticated ? 'Go Home' : 'Go to Login'),
            ),
          ],
        ),
      ),
    ),
    redirect: (context, state) {
      final currentAuth = ref.read(authStateProvider);
      final location = state.matchedLocation;
      final isLoggedIn = currentAuth.isAuthenticated;
      final isLoading = currentAuth.isLoading;

      debugPrint('[ROUTER] Redirecting from: $location, isLoggedIn: $isLoggedIn');

      // Prevent eager redirects while profile is still loading asynchronously
      if (isLoading && location != '/splash') {
        debugPrint('[ROUTER] Loading in progress, not redirecting');
        return null; 
      }

      final isSplash = location == '/splash';
      final isLogin = location == '/login';
      final isRegister = location == '/register';
      final isForgotPassword = location == '/forgot-password';
      final isVerifyCert = location.startsWith('/verify');

      if (isVerifyCert) return null;

      // Root redirect
      if (location == '/') {
        return isLoggedIn ? '/dashboard' : '/login';
      }

      if (!isLoggedIn) {
        if (isLogin || isRegister || isForgotPassword || isSplash) return null;
        return '/login';
      }

      if (isSplash) return '/dashboard';

      // Profile setup redirect removed per user request. Users go straight to dashboard.

      if (isLogin) return '/dashboard';

      // Enterprise Role Guards using centralized RoleConfig
      final roleConfig = ref.read(roleConfigProvider);
      final isGoingToAdmin = location.startsWith('/admin');
      final isGoingToScheduling = location.startsWith('/scheduling');
      final isGoingToCreateEvent = location == '/events/create';
      final isGoingToAppeals = location.startsWith('/appeals');
      final isGoingToScoreEntry = location.startsWith('/results/score');

      if (isGoingToAdmin && !roleConfig.isSuperAdmin) {
        return '/dashboard';
      }

      // Super Admin always has unrestricted access to every feature.
      // For all other members, enforce year-wise Member Visibility restrictions.
      if (!roleConfig.isSuperAdmin) {
        final vis = ref.read(yearVisibilityProvider(roleConfig.year));
        if (location.startsWith('/registration') && !vis.showServiceScanQr) {
          return '/dashboard';
        }
        if (location.startsWith('/assignments') && !vis.showServiceAssignCrew) {
          return '/dashboard';
        }
        if (location.startsWith('/students') && !vis.showServiceStudents) {
          return '/dashboard';
        }
        if (location.startsWith('/results') && !vis.showServiceResults) {
          return '/dashboard';
        }
        if (location.startsWith('/analytics') && !vis.showServiceAnalytics) {
          return '/dashboard';
        }
        if (location.startsWith('/leaderboard') && !vis.showNavLeaderboard) {
          return '/dashboard';
        }
        if (location.startsWith('/events') &&
            !vis.showNavEvents &&
            !vis.showServiceEvents) {
          return '/dashboard';
        }
      }

      if (isGoingToAppeals && !roleConfig.canViewAppeals) {
        return '/dashboard';
      }

      if (isGoingToScheduling && !roleConfig.canManageEventSchedule) {
        return '/dashboard';
      }

      if (isGoingToCreateEvent && !roleConfig.canCreateEvents) {
        return '/dashboard';
      }

      if (isGoingToScoreEntry && !roleConfig.canManageResults) {
        return '/dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/profile-setup',
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/results/score/:eventId',
        builder: (context, state) => ScoreEntryScreen(
          eventId: state.pathParameters['eventId']!,
        ),
      ),
      GoRoute(
        path: '/verify/:qrCode',
        builder: (context, state) => VerifyCertificateScreen(
          qrCode: state.pathParameters['qrCode']!,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const DashboardScreen()),
          ),
          GoRoute(
            path: '/events',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const EventsScreen()),
            routes: [
              GoRoute(
                path: 'create',
                pageBuilder: (context, state) => _iosModalPage(
                  state,
                  CreateEventScreen(eventToEdit: state.extra as Event?),
                ),
              ),
              GoRoute(
                path: ':eventId',
                pageBuilder: (context, state) => _iosPushPage(
                  state,
                  EventDetailScreen(eventId: state.pathParameters['eventId']!),
                ),
                routes: [
                  GoRoute(
                    path: 'participants',
                    pageBuilder: (context, state) => _iosPushPage(
                      state,
                      RegisteredParticipantsScreen(
                        eventId: state.pathParameters['eventId']!,
                        event: state.extra as Event?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'edit',
                    pageBuilder: (context, state) => _iosModalPage(
                      state,
                      CreateEventScreen(
                        eventToEdit: state.extra as Event?,
                        eventId: state.pathParameters['eventId'],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/students',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const StudentListScreen()),
            routes: [
              GoRoute(
                path: 'add',
                pageBuilder: (context, state) =>
                    _iosModalPage(state, const AddStudentScreen()),
              ),
              GoRoute(
                path: 'import',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const HistoricalImportScreen()),
              ),
              GoRoute(
                path: 'manage',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const DatabaseManagementScreen()),
              ),
              GoRoute(
                path: ':studentId',
                pageBuilder: (context, state) => _iosPushPage(
                  state,
                  StudentDetailScreen(
                    studentId: state.pathParameters['studentId']!,
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/registration',
            pageBuilder: (context, state) => _iosModalPage(
              state,
              RegistrationScreen(initialEvent: state.extra as Event?),
            ),
            routes: [
              GoRoute(
                path: 'scan',
                pageBuilder: (context, state) => _iosModalPage(
                  state,
                  RegistrationScreen(initialEvent: state.extra as Event?),
                ),
              ),
              GoRoute(
                path: 'team',
                pageBuilder: (context, state) => _iosModalPage(
                  state,
                  RegistrationScreen(initialEvent: state.extra as Event?),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/attendance',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const AttendanceScreen()),
            routes: [
              GoRoute(
                path: 'scan',
                pageBuilder: (context, state) =>
                    _iosModalPage(state, const AttendanceScanScreen()),
              ),
            ],
          ),
          GoRoute(
            path: '/assignments',
            pageBuilder: (context, state) => _iosPushPage(
              state,
              AssignmentScreen(initialEvent: state.extra as Event?),
            ),
          ),
          GoRoute(
            path: '/command-center/:eventId',
            pageBuilder: (context, state) => _iosPushPage(
              state,
              CommandCenterScreen(eventId: state.pathParameters['eventId']!),
            ),
          ),
          GoRoute(
            path: '/results',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const ResultsScreen()),
          ),
          GoRoute(
            path: '/rounds/:eventId',
            pageBuilder: (context, state) => _iosPushPage(
              state,
              RoundsScreen(eventId: state.pathParameters['eventId']!),
            ),
          ),
          GoRoute(
            path: '/certificates',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const CertificatesScreen()),
          ),
          GoRoute(
            path: '/feedback',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const FeedbackScreen()),
          ),
          GoRoute(
            path: '/reports/:eventId',
            pageBuilder: (context, state) => _iosPushPage(
              state,
              ReportScreen(eventId: state.pathParameters['eventId']!),
            ),
          ),
          GoRoute(
            path: '/appeals',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const AppealsScreen()),
          ),
          GoRoute(
            path: '/analytics',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const AnalyticsScreen()),
          ),
          GoRoute(
            path: '/leaderboard',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const LeaderboardScreen()),
          ),
          GoRoute(
            path: '/waiting-list/:eventId',
            pageBuilder: (context, state) => _iosPushPage(
              state,
              WaitingListScreen(eventId: state.pathParameters['eventId']!),
            ),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) =>
                _iosTabPage(state, const ProfileScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const SettingsScreen()),
          ),

          // Enterprise Extension Routes
          GoRoute(
            path: '/admin',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const AdminDashboardScreen()),
            routes: [
              GoRoute(
                path: 'auth-control',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const AuthControlScreen()),
              ),
              GoRoute(
                path: 'visibility',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const DashboardVisibilityScreen()),
              ),
              GoRoute(
                path: 'pending',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const PendingProfilesScreen()),
              ),
              GoRoute(
                path: 'members',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const MemberManagementScreen()),
              ),
              GoRoute(
                path: 'points',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const PointsManagementScreen()),
              ),
              GoRoute(
                path: 'yearly',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const YearlyDatabaseScreen()),
              ),
              GoRoute(
                path: 'import',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const HistoricalImportScreen()),
              ),
              GoRoute(
                path: 'audit',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const AuditDashboardScreen()),
              ),
              GoRoute(
                path: 'rulebook',
                pageBuilder: (context, state) =>
                    _iosPushPage(state, const RulebookManagementScreen()),
              ),
            ],
          ),
          GoRoute(
            path: '/rulebook/view',
            pageBuilder: (context, state) {
              final fileUrl = state.extra as String? ?? '';
              return _iosPushPage(
                  state, RulebookViewerScreen(fileUrl: fileUrl));
            },
          ),
          GoRoute(
            path: '/search',
            pageBuilder: (context, state) =>
                _iosModalPage(state, const GlobalSearchScreen()),
          ),
          GoRoute(
            path: '/scheduling',
            pageBuilder: (context, state) =>
                _iosPushPage(state, const EventSchedulingScreen()),
          ),
        ],
      ),
    ],
  );
});

