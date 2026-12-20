import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../auth/providers/auth_provider.dart';
import '../../admin/providers/visibility_settings_provider.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/config/role_config.dart';
import '../../../core/widgets/common_widgets.dart';

class AppShell extends ConsumerWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  static const Set<String> routesWithNavbar = Responsive.routesWithNavbar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final roleConfig = ref.watch(roleConfigProvider);
    final visibility = ref.watch(yearVisibilityProvider(roleConfig.year));
    final currentLocation = GoRouterState.of(context).matchedLocation;
    final bool shouldShowNavbar = routesWithNavbar.contains(currentLocation);
    final allNavItems = roleConfig.getNavItems();
    final navItems = roleConfig.isSuperAdmin
        ? allNavItems
        : allNavItems.where((item) => visibility.isNavVisible(item.route)).toList();
    final showFab = roleConfig.isSuperAdmin || visibility.showNavFab;

    int calculateSelectedIndex() {
      for (int i = 0; i < navItems.length; i++) {
        if (currentLocation.startsWith(navItems[i].route)) {
          return i;
        }
      }
      return 0;
    }

    void onItemTapped(int index) {
      if (index >= 0 && index < navItems.length) {
        context.go(navItems[index].route);
      }
    }

    final isEventsArea = currentLocation.startsWith('/events') ||
        currentLocation.startsWith('/scheduling');
    final fabIsCreate = isEventsArea && roleConfig.canCreateEvents;

    return Scaffold(
      backgroundColor: p.canvas,
      body: child,
      extendBody: shouldShowNavbar,
      bottomNavigationBar: shouldShowNavbar && navItems.isNotEmpty
          ? ClayBottomNavBar(
              selectedIndex: calculateSelectedIndex(),
              items: navItems,
              onDestinationSelected: onItemTapped,
              showFab: showFab,
              fabIcon: fabIsCreate ? Icons.add_rounded : Icons.qr_code_rounded,
              fabTooltip: fabIsCreate ? 'Create Event' : 'Quick Register',
              fabActive: currentLocation == '/events/create' ||
                  currentLocation == '/registration',
              onFabTap: () {
                if (fabIsCreate) {
                  context.push('/events/create');
                } else {
                  context.push('/registration');
                }
              },
            )
          : null,
    );
  }
}

/// Frosted iOS Glassmorphism bottom navigation dock + detached circular orb
/// with fluid horizontal scrub-to-switch gesture and haptic detents.
class ClayBottomNavBar extends StatefulWidget {
  final int selectedIndex;
  final List<NavBarItem> items;
  final ValueChanged<int> onDestinationSelected;
  final IconData fabIcon;
  final String fabTooltip;
  final bool fabActive;
  final bool showFab;
  final VoidCallback onFabTap;

  const ClayBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.items,
    required this.onDestinationSelected,
    this.fabIcon = Icons.qr_code_rounded,
    this.fabTooltip = 'Quick Register',
    this.fabActive = false,
    this.showFab = true,
    required this.onFabTap,
  });

  @override
  State<ClayBottomNavBar> createState() => _ClayBottomNavBarState();
}

class _ClayBottomNavBarState extends State<ClayBottomNavBar> {
  double? _scrubX;
  int? _scrubIndex;

  int _indexForDx(double dx, double totalWidth) {
    if (widget.items.isEmpty || totalWidth <= 0) return 0;
    final slotWidth = totalWidth / widget.items.length;
    return (dx / slotWidth).floor().clamp(0, widget.items.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    final r = Responsive(context);

    final Color glassSurfaceColor = isDark
        ? LitOpsTokens.glassBgDark
        : LitOpsTokens.glassBgLight;
    final Color glassBorderColor = isDark
        ? LitOpsTokens.glassBorderDark
        : Colors.black.withValues(alpha: 0.06);

    final navShadow = [
      BoxShadow(
        color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.09),
        offset: const Offset(0, 8),
        blurRadius: 24,
      ),
    ];

    final double offsetY = 22;
    return SizedBox(
      height: 62 + 16 + bottomSafe,
      child: RepaintBoundary(
        child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Subtle bottom fade mask beneath the frosted glass dock
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68 + bottomSafe,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      p.canvas.withValues(alpha: isDark ? 0.30 : 0.18),
                      p.canvas.withValues(alpha: isDark ? 0.08 : 0.04),
                      p.canvas.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Frosted Glassmorphic Pill + Detached Circular Glassmorphic Orb
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 16 + bottomSafe),
            child: Row(
              children: [
                Expanded(
                  child: IosAppear(
                    index: 0,
                    offsetY: offsetY,
                    duration: const Duration(milliseconds: 360),
                    child: Container(
                    height: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: navShadow,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: LitOpsTokens.glassFrost,
                          sigmaY: LitOpsTokens.glassFrost,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: glassSurfaceColor,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: glassBorderColor,
                              width: 1.0,
                            ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final double totalWidth = constraints.maxWidth;
                              final double slotWidth = widget.items.isNotEmpty
                                  ? totalWidth / widget.items.length
                                  : totalWidth;
                              final int effectiveIndex =
                                  _scrubIndex ?? widget.selectedIndex;
                              final bool showPill = effectiveIndex >= 0 &&
                                  effectiveIndex < widget.items.length &&
                                  (!widget.fabActive || _scrubX != null);
                              final double pillLeft = _scrubX != null
                                  ? (_scrubX! - slotWidth / 2)
                                      .clamp(0.0, totalWidth - slotWidth)
                                  : effectiveIndex * slotWidth;

                              return GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onHorizontalDragStart: (d) {
                                  final idx =
                                      _indexForDx(d.localPosition.dx, totalWidth);
                                  setState(() {
                                    _scrubX = d.localPosition.dx;
                                    _scrubIndex = idx;
                                  });
                                  HapticFeedback.selectionClick();
                                },
                                onHorizontalDragUpdate: (d) {
                                  final idx =
                                      _indexForDx(d.localPosition.dx, totalWidth);
                                  if (idx != _scrubIndex) {
                                    HapticFeedback.selectionClick();
                                  }
                                  setState(() {
                                    _scrubX = d.localPosition.dx;
                                    _scrubIndex = idx;
                                  });
                                },
                                onHorizontalDragEnd: (_) {
                                  final target = _scrubIndex;
                                  setState(() {
                                    _scrubX = null;
                                    _scrubIndex = null;
                                  });
                                  if (target != null &&
                                      target != widget.selectedIndex) {
                                    widget.onDestinationSelected(target);
                                  }
                                },
                                onHorizontalDragCancel: () {
                                  setState(() {
                                    _scrubX = null;
                                    _scrubIndex = null;
                                  });
                                },
                                child: Stack(
                                  children: [
                                    if (showPill)
                                      AnimatedPositioned(
                                        duration: _scrubX != null
                                            ? Duration.zero
                                            : const Duration(milliseconds: 280),
                                        curve: LitOpsTokens.iosSpringCurve,
                                        left: pillLeft,
                                        top: 0,
                                        bottom: 0,
                                        width: slotWidth,
                                        child: AnimatedScale(
                                          scale: _scrubX != null ? 1.05 : 1.0,
                                          duration:
                                              const Duration(milliseconds: 140),
                                          curve: LitOpsTokens.iosSpringCurve,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              color: isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.14)
                                                  : Colors.black
                                                      .withValues(alpha: 0.065),
                                            ),
                                          ),
                                        ),
                                      ),
                                    Row(
                                      children: List.generate(
                                          widget.items.length, (index) {
                                        final item = widget.items[index];
                                        final active =
                                            effectiveIndex == index &&
                                                (!widget.fabActive ||
                                                    _scrubX != null);
                                        return Expanded(
                                          child: GestureDetector(
                                            onTap: () {
                                              if (widget.selectedIndex !=
                                                  index) {
                                                HapticFeedback.selectionClick();
                                              }
                                              widget
                                                  .onDestinationSelected(index);
                                            },
                                            behavior: HitTestBehavior.opaque,
                                            child: SizedBox(
                                              height: 50,
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  AnimatedScale(
                                                    scale: active ? 1.1 : 1.0,
                                                    duration: const Duration(
                                                        milliseconds: 220),
                                                    curve:
                                                        LitOpsTokens.iosPopCurve,
                                                    child: Icon(
                                                      active
                                                          ? item.selectedIcon
                                                          : item.icon,
                                                      size: r.icon(20),
                                                      color: active
                                                          ? p.iosBlue
                                                          : p.textPrimary
                                                              .withValues(
                                                              alpha: isDark
                                                                  ? 0.85
                                                                  : 0.78,
                                                            ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    item.label,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: GoogleFonts.inter(
                                                      color: active
                                                          ? p.iosBlue
                                                          : p.textSecondary,
                                                      fontSize: 9.5,
                                                      fontWeight: active
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      height: 1.15,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    ),
                  ),
                ),

                if (widget.showFab) ...[
                const SizedBox(width: 10),

                // Detached 62x62 Frosted Glassmorphic Action Circle
                IosAppear(
                  index: 2,
                  offsetY: offsetY,
                  duration: const Duration(milliseconds: 360),
                  child: Tooltip(
                  message: widget.fabTooltip,
                  child: IosPressScale(
                    onTap: widget.onFabTap,
                    pressedScale: 0.90,
                    withHaptic: true,
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: navShadow,
                      ),
                      child: ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(
                            sigmaX: LitOpsTokens.glassFrost,
                            sigmaY: LitOpsTokens.glassFrost,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: LitOpsTokens.iosSpringCurve,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.fabActive
                                  ? p.iosBlue.withValues(alpha: 0.16)
                                  : glassSurfaceColor,
                              border: Border.all(
                                color: widget.fabActive
                                    ? p.iosBlue.withValues(alpha: 0.35)
                                    : glassBorderColor,
                                width: 1.0,
                              ),
                            ),
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: LitOpsTokens.iosPopCurve,
                                switchOutCurve: Curves.easeOut,
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                  scale: anim,
                                  child: FadeTransition(
                                    opacity: anim,
                                    child: child,
                                  ),
                                ),
                                child: Icon(
                                  widget.fabIcon,
                                  key: ValueKey(widget.fabIcon.codePoint),
                                  size: r.icon(22),
                                  color: widget.fabActive
                                      ? p.iosBlue
                                      : LitOpsTokens.iosBlue,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                ),
                ],
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}
