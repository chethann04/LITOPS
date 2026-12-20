import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/litops_tokens.dart';
import '../theme/theme.dart';
import '../utils/responsive.dart';

// ── Adaptive Design Tokens (Synced to Light/Dark Theme) ──────────────────────
class LitColors {
  static bool get isDark => LitThemeState.isDark;

  static Color get void_ => isDark ? LitOpsTokens.canvasDark : LitOpsTokens.canvasLight;
  static Color get clay => isDark ? LitOpsTokens.cardDark : LitOpsTokens.cardLight;
  static Color get clay2 => isDark ? LitOpsTokens.stripDark : LitOpsTokens.stripLight;
  static Color get clay3 => isDark ? LitOpsTokens.subtleDark : LitOpsTokens.subtleLight;
  static Color get border => isDark ? LitOpsTokens.borderSoftDark : LitOpsTokens.borderSoftLight;
  static Color get borderStrong =>
      isDark ? LitOpsTokens.borderStrongDark : LitOpsTokens.borderStrongLight;

  static Color get bone => isDark ? LitOpsTokens.primaryInkDark : LitOpsTokens.primaryInk;
  static Color get ash =>
      isDark ? LitOpsTokens.textSecondaryDark : LitOpsTokens.textSecondaryLight;
  static Color get muted =>
      isDark ? LitOpsTokens.textMutedDark : LitOpsTokens.textMutedLight;

  // Primary accent (iOS Blue instead of monochrome black)
  static Color get ember =>
      isDark ? LitOpsTokens.brandBlueDark : LitOpsTokens.brandBlueLight;
  static Color get emberDark =>
      isDark ? LitOpsTokens.brandIndigoDark : LitOpsTokens.brandIndigoLight;
  static Color get onEmber => const Color(0xFFFFFFFF);

  static Color get iosBlue => isDark ? LitOpsTokens.iosBlueDark : LitOpsTokens.iosBlue;
  static Color get amber => isDark ? LitOpsTokens.statusAmberDark : LitOpsTokens.statusAmber;
  static Color get moss => isDark ? LitOpsTokens.statusGreenDark : LitOpsTokens.statusGreen;
  static Color get coral => isDark ? LitOpsTokens.statusRedDark : LitOpsTokens.statusRed;
  static Color get blueFg => isDark ? LitOpsTokens.statusBlueDark : LitOpsTokens.statusBlue;

  static Color get greenBg => isDark ? LitOpsTokens.greenBgDark : LitOpsTokens.greenBgLight;
  static Color get amberBg => isDark ? LitOpsTokens.amberBgDark : LitOpsTokens.amberBgLight;
  static Color get redBg => isDark ? LitOpsTokens.redBgDark : LitOpsTokens.redBgLight;
  static Color get blueBg => isDark ? LitOpsTokens.blueBgDark : LitOpsTokens.blueBgLight;
}

// Legacy painter exports kept as clean no-ops/subtle borders so existing imports remain intact.
class InsetShadowPainter extends CustomPainter {
  final BorderRadius borderRadius;
  final List<BoxShadow> insetShadows;

  InsetShadowPainter({
    required this.borderRadius,
    required this.insetShadows,
  });

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant InsetShadowPainter oldDelegate) => false;
}

class RadialGlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ── Editorial Monochrome Surfaces & iOS Physics Helpers ──────────────────────

/// Tactile iOS spring press-scale wrapper (`0.95–0.98` down, bouncy spring back).
class IosPressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool withHaptic;

  const IosPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.withHaptic = false,
  });

  @override
  State<IosPressScale> createState() => _IosPressScaleState();
}

class _IosPressScaleState extends State<IosPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        if (widget.withHaptic) {
          HapticFeedback.selectionClick();
        }
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: _pressed
            ? const Duration(milliseconds: 90)
            : const Duration(milliseconds: 220),
        curve: _pressed ? Curves.easeOut : LitOpsTokens.iosPopCurve,
        child: widget.child,
      ),
    );
  }
}

/// GPU-friendly iOS staggered spring arrival animation.
/// Uses FadeTransition/SlideTransition/ScaleTransition (no saveLayer cost)
/// and skips animation automatically for offscreen list items (index > 6).
class IosAppear extends StatefulWidget {
  final Widget child;
  final int index;
  final double offsetY;
  final Duration duration;

  const IosAppear({
    super.key,
    required this.child,
    this.index = 0,
    this.offsetY = 16,
    this.duration = const Duration(milliseconds: 340),
  });

  @override
  State<IosAppear> createState() => _IosAppearState();
}

class _IosAppearState extends State<IosAppear>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _fade;
  Animation<Offset>? _slide;
  Animation<double>? _scale;
  bool _skipped = false;

  @override
  void initState() {
    super.initState();
    // Skip animation for items far down a scrollable list so scrolling stays 120fps.
    if (widget.index > 6) {
      _skipped = true;
      return;
    }
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    final curved = CurvedAnimation(
      parent: _controller!,
      curve: LitOpsTokens.iosSpringCurve,
    );
    _fade = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100.0),
      end: Offset.zero,
    ).animate(curved);
    _scale = Tween<double>(begin: 0.975, end: 1.0).animate(curved);

    final delayMs = widget.index.clamp(0, 6) * 35;
    if (delayMs == 0) {
      _controller!.forward();
    } else {
      Future.delayed(Duration(milliseconds: delayMs), () {
        if (mounted && _controller != null) _controller!.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_skipped || _controller == null) return widget.child;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _fade!,
        child: SlideTransition(
          position: _slide!,
          child: ScaleTransition(
            scale: _scale!,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// `.surface-card`: Clean 22px radius card with 1px hairline border & soft ambient shadow.
class ClayCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? color;
  final double? width;
  final double? height;

  const ClayCard({
    super.key,
    required this.child,
    this.borderRadius = LitOpsTokens.cardRadius,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
    this.color,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final br = BorderRadius.circular(borderRadius);
    final bg = color ?? p.card;

    Widget content = Padding(
      padding: padding ?? const EdgeInsets.all(14.0),
      child: child,
    );

    final card = Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: br,
        border: Border.all(color: borderColor ?? p.borderSoft, width: 1.0),
        boxShadow: p.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: content,
      ),
    );

    if (onTap != null) {
      // Single tap handler via IosPressScale (prevents double-push from nested InkWell).
      return IosPressScale(
        onTap: onTap,
        pressedScale: 0.985,
        child: card,
      );
    }
    return card;
  }
}

/// `.surface-subtle` / `.surface-strip`: Soft monochrome inset surface.
class ClayInsetCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final BorderSide? border;
  final double? width;
  final double? height;

  const ClayInsetCard({
    super.key,
    required this.child,
    this.borderRadius = LitOpsTokens.subtleRadius,
    this.padding,
    this.margin,
    this.color,
    this.border,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final br = BorderRadius.circular(borderRadius);
    final bg = color ?? p.subtle;

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }

    return Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: br,
        border: border != null
            ? Border.fromBorderSide(border!)
            : Border.all(color: p.borderSoft, width: 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        child: content,
      ),
    );
  }
}

/// `.surface-strip`: Soft 3-column summary metric bar (`#ECECEF` light / `#1F1F24` dark).
class SurfaceStrip extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;

  const SurfaceStrip({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = LitOpsTokens.stripRadius,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: p.strip,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: p.borderSoft, width: 1.0),
      ),
      child: child,
    );
  }
}

/// iOS frosted Glassmorphic circular action button (40x40 default).
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? iconColor;
  final Color? fillColor;
  final double size;
  final Widget? badge;
  final bool useGlass;

  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.iconColor,
    this.fillColor,
    this.size = 40,
    this.badge,
    this.useGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final circleBg = fillColor ??
        (useGlass
            ? (isDark ? LitOpsTokens.glassBgDark : LitOpsTokens.glassBgLight)
            : p.card);
    final borderCol = useGlass
        ? (isDark
            ? LitOpsTokens.glassBorderDark
            : Colors.black.withValues(alpha: 0.06))
        : p.borderSoft;

    final inner = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: circleBg,
        shape: BoxShape.circle,
        border: Border.all(color: borderCol, width: 1.0),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            icon,
            size: size * 0.45,
            color: iconColor ?? (onTap == null ? p.textMuted : p.textPrimary),
          ),
          if (badge != null) badge!,
        ],
      ),
    );

    final Widget shell = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.06),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      // Skip redundant BackdropFilter inside already-blurred AppBars for 60/120fps scrolling.
      child: inner,
    );

    final btn = IosPressScale(
      onTap: onTap,
      pressedScale: 0.91,
      withHaptic: true,
      child: shell,
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: btn);
    }
    return btn;
  }
}

/// `.pill-dark` / `.surface-subtle` pill CTA button matching the prototype.
class ClayButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isGhost;
  final bool isDanger;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;

  const ClayButton({
    super.key,
    required this.child,
    this.onPressed,
    this.isPrimary = true,
    this.isGhost = false,
    this.isDanger = false,
    this.width,
    this.height,
    this.padding,
    this.borderRadius = 999.0,
  });

  @override
  State<ClayButton> createState() => _ClayButtonState();
}

class _ClayButtonState extends State<ClayButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    final bool disabled = widget.onPressed == null;
    final br = BorderRadius.circular(widget.borderRadius);

    Color bgColor;
    Color fgColor;
    Border? border;
    List<BoxShadow>? shadows;

    if (disabled) {
      bgColor = p.strip;
      fgColor = p.textMuted;
      border = Border.all(color: p.borderSoft, width: 1.0);
    } else if (widget.isGhost) {
      bgColor = p.subtle;
      fgColor = p.textPrimary;
      border = Border.all(color: p.borderSoft, width: 1.0);
    } else if (widget.isDanger) {
      bgColor = p.redBg;
      fgColor = p.redFg;
      border = Border.all(color: p.redFg.withValues(alpha: 0.25), width: 1.0);
    } else {
      bgColor = p.accentDark;
      fgColor = p.accentDarkFg;
      shadows = [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          offset: const Offset(0, 3),
          blurRadius: 10,
        ),
      ];
    }

    Widget content = DefaultTextStyle.merge(
      style: GoogleFonts.inter(
        color: fgColor,
        fontWeight: FontWeight.w700,
        fontSize: r.sp(13),
        letterSpacing: -0.15,
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: fgColor, size: r.icon(16)),
        child: widget.child,
      ),
    );

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _isPressed = true),
      onTapUp: disabled
          ? null
          : (_) {
              setState(() => _isPressed = false);
              HapticFeedback.selectionClick();
              widget.onPressed?.call();
            },
      onTapCancel: disabled ? null : () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: _pressedDuration(_isPressed),
        curve: _isPressed ? Curves.easeOut : LitOpsTokens.iosPopCurve,
        child: AnimatedContainer(
          duration: LitOpsTokens.iosFastDuration,
          curve: LitOpsTokens.iosSpringCurve,
          width: widget.width,
          height: widget.height,
          alignment: Alignment.center,
          padding: widget.padding ??
              EdgeInsets.symmetric(horizontal: r.w(18), vertical: r.h(12)),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: br,
            border: border,
            boxShadow: shadows,
          ),
          child: content,
        ),
      ),
    );
  }

  Duration _pressedDuration(bool pressed) =>
      Duration(milliseconds: pressed ? 90 : 220);
}

/// `.phone-input`: Subtle `#F2F2F5` / `#1D1D22` rounded-14 field with dark focus ring.
class ClayTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onTap;
  final bool readOnly;
  final FocusNode? focusNode;
  final int? maxLines;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;

  const ClayTextField({
    super.key,
    this.controller,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.validator,
    this.onTap,
    this.readOnly = false,
    this.focusNode,
    this.maxLines = 1,
    this.textInputAction,
    this.onFieldSubmitted,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    final br = BorderRadius.circular(r.radius(LitOpsTokens.inputRadius));

    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      onChanged: onChanged,
      validator: validator,
      onTap: onTap,
      readOnly: readOnly,
      focusNode: focusNode,
      maxLines: maxLines,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      autofillHints: autofillHints,
      style: GoogleFonts.inter(
        color: p.textPrimary,
        fontSize: r.sp(13),
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: GoogleFonts.inter(
          color: p.textMuted,
          fontSize: r.sp(13),
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: prefixIcon != null
            ? IconTheme.merge(
                data: IconThemeData(color: p.textMuted, size: r.icon(17)),
                child: prefixIcon!,
              )
            : null,
        suffixIcon: suffixIcon != null
            ? IconTheme.merge(
                data: IconThemeData(color: p.textMuted, size: r.icon(17)),
                child: suffixIcon!,
              )
            : null,
        filled: true,
        fillColor: p.subtle,
        enabledBorder: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: p.borderSoft, width: 1.5),
        ),
        border: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: p.borderSoft, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: p.accentDark, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: br,
          borderSide: BorderSide(color: p.redFg, width: 1.5),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: r.w(14),
          vertical: r.h(12),
        ),
      ),
    );
  }
}

/// `.progress-track`: 5px height pill progress bar.
class ClayProgressBar extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final Color? color;

  const ClayProgressBar({super.key, required this.progress, this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 5.0,
      decoration: BoxDecoration(
        color: p.strip,
        borderRadius: BorderRadius.circular(999),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: progress.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 420),
            curve: LitOpsTokens.iosSpringCurve,
            builder: (context, value, child) => FractionallySizedBox(
              widthFactor: value,
              child: child,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: color ?? p.accentDark,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS native-style pill switch (`#34C759` green active track matching iOS reference).
class ClaySwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const ClaySwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor =
        isDark ? LitOpsTokens.iosGreenDark : LitOpsTokens.iosGreen;
    final inactiveColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0xFFE5E5EA);

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: LitOpsTokens.iosSpringCurve,
        width: 51,
        height: 31,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? activeColor : inactiveColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 220),
          curve: LitOpsTokens.iosPopCurve,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  offset: const Offset(0, 2),
                  blurRadius: 5,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  offset: const Offset(0, 1),
                  blurRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── LitLifeAppBar ────────────────────────────────────────────────────────────
class LitLifeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showBack;
  final String? fallbackRoute;
  final VoidCallback? onBack;
  final PreferredSizeWidget? bottom;

  const LitLifeAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.showBack = false,
    this.fallbackRoute,
    this.onBack,
    this.bottom,
  });

  String _resolveFallbackRoute(BuildContext context) {
    if (fallbackRoute != null) return fallbackRoute!;
    try {
      final loc = GoRouterState.of(context).matchedLocation;
      if (loc.startsWith('/admin/')) return '/admin';
      if (loc.startsWith('/events/')) return '/events';
      if (loc.startsWith('/students/')) return '/students';
      if (loc.startsWith('/results/')) return '/results';
      if (loc.startsWith('/settings')) return '/profile';
    } catch (_) {}
    return '/dashboard';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Widget? resolvedLeading = leading ??
        (showBack
            ? Center(
                child: Padding(
                  padding: EdgeInsets.only(left: r.w(12)),
                  child: CircleIconButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    size: 38,
                    tooltip: 'Back',
                    onTap: onBack ??
                        () {
                          final route = ModalRoute.of(context);
                          if (route != null && !route.isCurrent) return;
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(_resolveFallbackRoute(context));
                          }
                        },
                  ),
                ),
              )
            : null);

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      flexibleSpace: RepaintBoundary(
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: LitOpsTokens.glassFrost,
              sigmaY: LitOpsTokens.glassFrost,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: isDark
                    ? LitOpsTokens.canvasDark.withValues(alpha: 0.84)
                    : LitOpsTokens.canvasLight.withValues(alpha: 0.88),
                border: bottom == null
                    ? Border(
                        bottom: BorderSide(
                          color: p.borderSoft,
                          width: 0.5,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w700,
          fontSize: r.sp(16),
          letterSpacing: -0.4,
          color: p.textPrimary,
        ),
      ),
      leading: resolvedLeading,
      leadingWidth: resolvedLeading != null ? r.w(56) : null,
      automaticallyImplyLeading: showBack || leading != null,
      actions: actions,
      bottom: bottom,
    );
  }

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0.0));
}

// ── Loading, Error, Empty Views ──────────────────────────────────────────────
class LoadingView extends StatelessWidget {
  final String? message;

  const LoadingView({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CupertinoActivityIndicator(radius: 13, color: p.textPrimary),
          if (message != null) ...[
            SizedBox(height: r.h(16)),
            Text(
              message!,
              style: GoogleFonts.inter(
                color: p.textSecondary,
                fontSize: r.sp(13),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorView({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(r.w(24)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, size: r.icon(56), color: p.redFg),
            SizedBox(height: r.h(14)),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: p.textPrimary,
                fontSize: r.sp(14),
                fontWeight: FontWeight.w500,
              ),
            ),
            if (onRetry != null) ...[
              SizedBox(height: r.h(20)),
              ClayButton(
                onPressed: onRetry,
                width: r.w(140),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded, size: r.icon(16)),
                    SizedBox(width: r.w(8)),
                    const Text('Retry'),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(r.w(32)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: r.icon(64), color: p.textMuted),
            SizedBox(height: r.h(14)),
            Text(
              title,
              style: GoogleFonts.inter(
                color: p.textPrimary,
                fontSize: r.sp(15),
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            if (subtitle != null) ...[
              SizedBox(height: r.h(6)),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: p.textSecondary,
                  fontSize: r.sp(12.5),
                ),
              ),
            ],
            if (action != null) ...[
              SizedBox(height: r.h(20)),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

// ── StatCard ─────────────────────────────────────────────────────────────────
class StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? color;
  final String? subtitle;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    return ClayCard(
      onTap: onTap,
      borderRadius: LitOpsTokens.cardRadius,
      padding: EdgeInsets.all(r.w(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: r.sp(11),
              fontWeight: FontWeight.w500,
              color: p.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: r.h(4)),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: r.sp(22),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              color: p.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null) ...[
            SizedBox(height: r.h(4)),
            Text(
              subtitle!,
              style: GoogleFonts.inter(
                fontSize: r.sp(10.5),
                fontWeight: FontWeight.w600,
                color: color ?? p.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

// ── Status & Category Chips ──────────────────────────────────────────────────
class StatusChip extends StatelessWidget {
  final String label;
  final Color? color;
  final bool isCursive;

  const StatusChip({
    super.key,
    required this.label,
    this.color,
    this.isCursive = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);

    final lower = label.toLowerCase().replaceAll(' ', '_');
    Color fgColor;
    Color bgColor;

    if (color != null) {
      fgColor = color!;
      if (color == p.greenFg || color == LitOpsTokens.statusGreen || color == LitOpsTokens.statusGreenDark) {
        bgColor = p.greenBg;
      } else if (color == p.amberFg || color == LitOpsTokens.statusAmber || color == LitOpsTokens.statusAmberDark) {
        bgColor = p.amberBg;
      } else if (color == p.redFg || color == LitOpsTokens.statusRed || color == LitOpsTokens.statusRedDark) {
        bgColor = p.redBg;
      } else if (color == p.blueFg || color == p.iosBlue || color == LitOpsTokens.statusBlue || color == LitOpsTokens.iosBlue) {
        bgColor = p.blueBg;
      } else {
        bgColor = color!.withValues(alpha: 0.14);
      }
    } else if (lower.contains('ongoing') ||
        lower.contains('open') && lower.contains('reg') == false && lower == 'open' ||
        lower == 'present' ||
        lower == 'verified' ||
        lower == 'published' ||
        lower == 'approved' ||
        lower == 'completed' ||
        lower == 'active' ||
        lower == 'live') {
      fgColor = p.greenFg;
      bgColor = p.greenBg;
    } else if (lower.contains('reg') ||
        lower.contains('season') ||
        lower.contains('admin') ||
        lower.contains('public') ||
        lower.contains('blue')) {
      fgColor = p.blueFg;
      bgColor = p.blueBg;
    } else if (lower.contains('pending') ||
        lower.contains('waiting') ||
        lower.contains('upcoming')) {
      fgColor = p.amberFg;
      bgColor = p.amberBg;
    } else if (lower.contains('live_ops') ||
        lower.contains('reject') ||
        lower.contains('danger') ||
        lower.contains('alert') ||
        lower.contains('cancel') ||
        lower.contains('absent')) {
      fgColor = p.redFg;
      bgColor = p.redBg;
    } else {
      fgColor = p.textSecondary;
      bgColor = p.strip;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: LitOpsTokens.iosSpringCurve,
      padding: EdgeInsets.symmetric(horizontal: r.w(9), vertical: r.h(3.5)),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: LitOpsTokens.iosSpringCurve,
        child: Row(
          key: ValueKey(label),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: fgColor,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              color: fgColor,
              fontSize: r.sp(10.5),
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class CategoryChip extends StatelessWidget {
  final String category;
  final bool active;
  final VoidCallback? onTap;

  const CategoryChip({
    super.key,
    required this.category,
    this.active = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);

    IconData getIcon(String cat) {
      switch (cat.toLowerCase()) {
        case 'balwaan':
          return Icons.fitness_center_rounded;
        case 'buddhimaan':
          return Icons.lightbulb_outline_rounded;
        case 'darpan':
          return Icons.mic_none_rounded;
        case 'kalakruthi':
          return Icons.palette_outlined;
        default:
          return Icons.event_rounded;
      }
    }

    final displayLabel =
        category.isEmpty ? '' : category[0].toUpperCase() + category.substring(1);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(horizontal: r.w(12), vertical: r.h(7)),
        decoration: BoxDecoration(
          color: active ? p.accentDark : p.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? p.accentDark : p.borderSoft,
            width: 1.0,
          ),
          boxShadow: active ? null : p.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              getIcon(category),
              size: r.icon(13),
              color: active ? p.accentDarkFg : p.textSecondary,
            ),
            SizedBox(width: r.w(6)),
            Text(
              displayLabel,
              style: GoogleFonts.inter(
                color: active ? p.accentDarkFg : p.textPrimary,
                fontSize: r.sp(11.5),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SearchBar ────────────────────────────────────────────────────────────────
class LitSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  const LitSearchBar({
    super.key,
    required this.controller,
    this.hintText = 'Search...',
    this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return ClayTextField(
      controller: controller,
      hintText: hintText,
      prefixIcon: const Icon(Icons.search_rounded),
      onChanged: onChanged,
      suffixIcon: controller.text.isNotEmpty
          ? GestureDetector(
              child: const Icon(Icons.clear_rounded),
              onTap: () {
                controller.clear();
                onClear?.call();
                onChanged?.call('');
              },
            )
          : null,
    );
  }
}

// ── LitCard ──────────────────────────────────────────────────────────────────
class LitCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? color;

  const LitCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ClayCard(
      padding: padding,
      margin: margin,
      onTap: onTap,
      borderColor: borderColor,
      color: color,
      child: child,
    );
  }
}

// ── iOS Glassmorphic ConfirmDialog ───────────────────────────────────────────
class ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final Color? confirmColor;
  final VoidCallback onConfirm;

  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Confirm',
    this.cancelText = 'Cancel',
    this.confirmColor,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDestructive = confirmColor == LitColors.coral ||
        confirmColor == p.redFg ||
        confirmColor == LitOpsTokens.iosDestructiveRed ||
        confirmColor == Colors.red ||
        confirmColor == Colors.redAccent;

    final destructiveRed = isDark
        ? LitOpsTokens.iosDestructiveRedDark
        : LitOpsTokens.iosDestructiveRed;
    final pillFill = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF787880).withValues(alpha: 0.14);
    final glassFill = isDark
        ? const Color(0xFF26262C).withValues(alpha: 0.84)
        : Colors.white.withValues(alpha: 0.84);
    final glassBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.88);

    Widget buildPillAction({
      required String label,
      required Color textColor,
      required Color bgColor,
      FontWeight fontWeight = FontWeight.w600,
      required VoidCallback onTap,
    }) {
      return IosPressScale(
        onTap: onTap,
        pressedScale: 0.955,
        withHaptic: true,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: textColor,
              fontSize: 15,
              fontWeight: fontWeight,
              letterSpacing: -0.2,
            ),
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.18),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              decoration: BoxDecoration(
                color: glassFill,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: glassBorder, width: 1.0),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: isDestructive
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    textAlign:
                        isDestructive ? TextAlign.center : TextAlign.start,
                    style: GoogleFonts.inter(
                      color: p.textPrimary,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (message.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign:
                          isDestructive ? TextAlign.center : TextAlign.start,
                      style: GoogleFonts.inter(
                        color: p.textSecondary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (isDestructive) ...[
                    buildPillAction(
                      label: confirmText,
                      textColor: destructiveRed,
                      bgColor: pillFill,
                      fontWeight: FontWeight.w600,
                      onTap: () {
                        onConfirm();
                        Navigator.of(context).pop(true);
                      },
                    ),
                    const SizedBox(height: 8),
                    buildPillAction(
                      label: cancelText,
                      textColor: p.textPrimary,
                      bgColor: pillFill,
                      fontWeight: FontWeight.w600,
                      onTap: () => Navigator.of(context).pop(false),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: buildPillAction(
                            label: cancelText,
                            textColor: p.textPrimary,
                            bgColor: pillFill,
                            onTap: () => Navigator.of(context).pop(false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: buildPillAction(
                            label: confirmText,
                            textColor: p.textPrimary,
                            bgColor: isDark
                                ? Colors.white.withValues(alpha: 0.22)
                                : const Color(0xFFDCDCE2)
                                    .withValues(alpha: 0.72),
                            fontWeight: FontWeight.w700,
                            onTap: () {
                              onConfirm();
                              Navigator.of(context).pop(true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    Color? confirmColor,
    required VoidCallback onConfirm,
  }) async {
    final bool isDestructive = confirmColor == LitColors.coral ||
        confirmColor == LitOpsTokens.iosDestructiveRed ||
        confirmColor == Colors.red ||
        confirmColor == Colors.redAccent;
    if (isDestructive) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss Dialog',
      barrierColor: Colors.black.withValues(alpha: 0.28),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, anim, secondary) => ConfirmDialog(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        confirmColor: confirmColor,
        onConfirm: onConfirm,
      ),
      transitionBuilder: (ctx, anim, secondary, child) {
        final bool reverse = anim.status == AnimationStatus.reverse;
        final curved = CurvedAnimation(
          parent: anim,
          curve: reverse ? Curves.easeOutCubic : LitOpsTokens.iosPopCurve,
        );
        final scaleTween = reverse
            ? Tween<double>(begin: 0.94, end: 1.0)
            : Tween<double>(begin: 1.12, end: 1.0);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: scaleTween.animate(curved),
            child: child,
          ),
        );
      },
    );
    return result ?? false;
  }
}

// ── UserAvatar ───────────────────────────────────────────────────────────────
class UserAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double radius;

  const UserAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 18,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    final scaledRadius = r.radius(radius);
    final initials = name.trim().isNotEmpty
        ? name.trim().split(RegExp(r'\s+')).take(2).map((w) => w[0].toUpperCase()).join()
        : '?';

    return Container(
      width: scaledRadius * 2,
      height: scaledRadius * 2,
      decoration: BoxDecoration(
        color: p.accentDark,
        shape: BoxShape.circle,
        border: Border.all(color: p.borderSoft, width: 1.0),
        image: imageUrl != null && imageUrl!.startsWith('http')
            ? DecorationImage(
                image: NetworkImage(imageUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: (imageUrl == null || !imageUrl!.startsWith('http'))
          ? Text(
              initials,
              style: GoogleFonts.inter(
                fontSize: scaledRadius * 0.72,
                fontWeight: FontWeight.w700,
                color: p.accentDarkFg,
              ),
            )
          : null,
    );
  }
}

// ── iOS 26 Glassmorphism & Grouped UI Primitives ─────────────────────────────

class IosMenuQuickSegment {
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  const IosMenuQuickSegment({
    required this.icon,
    required this.tooltip,
    this.selected = false,
    required this.onTap,
  });
}

class IosMenuAction {
  final IconData icon;
  final String label;
  final String? subtitle;
  final bool hasChevron;
  final bool isDestructive;
  final bool isDisabled;
  final VoidCallback onTap;

  const IosMenuAction({
    required this.icon,
    required this.label,
    this.subtitle,
    this.hasChevron = false,
    this.isDestructive = false,
    this.isDisabled = false,
    required this.onTap,
  });
}

/// Opens a frosted Glassmorphic popover menu anchored below [anchorContext]
/// matching Pages 3, 9, and 11 of the iOS UI reference doc.
Future<void> showIosPopoverMenu({
  required BuildContext anchorContext,
  List<IosMenuQuickSegment>? quickSegments,
  required List<IosMenuAction> actions,
}) async {
  final box = anchorContext.findRenderObject() as RenderBox?;
  final overlay =
      Overlay.of(anchorContext).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null) return;

  final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
  final bottomRight = box.localToGlobal(
    box.size.bottomRight(Offset.zero),
    ancestor: overlay,
  );
  final screenSize = overlay.size;
  const double menuWidth = 250;
  final double left = (bottomRight.dx - menuWidth)
      .clamp(12.0, (screenSize.width - menuWidth - 12.0).clamp(12.0, 9999.0));
  final double top = (bottomRight.dy + 8)
      .clamp(16.0, (screenSize.height - 320.0).clamp(16.0, 9999.0));

  HapticFeedback.lightImpact();

  await showGeneralDialog<void>(
    context: anchorContext,
    barrierDismissible: true,
    barrierLabel: 'Dismiss Menu',
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, anim, _) => const SizedBox.shrink(),
    transitionBuilder: (ctx, anim, _, __) {
      final p = ctx.palette;
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final glassBg = isDark
          ? const Color(0xFF242429).withValues(alpha: 0.86)
          : Colors.white.withValues(alpha: 0.88);
      final glassBorder = isDark
          ? Colors.white.withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.94);
      final destructiveRed = isDark
          ? LitOpsTokens.iosDestructiveRedDark
          : LitOpsTokens.iosDestructiveRed;

      final bool isReverse = anim.status == AnimationStatus.reverse;
      final curved = CurvedAnimation(
        parent: anim,
        curve: isReverse ? Curves.easeOutCubic : LitOpsTokens.iosPopCurve,
      );
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              behavior: HitTestBehavior.translucent,
            ),
          ),
          Positioned(
            left: left,
            top: top,
            width: menuWidth,
            child: FadeTransition(
              opacity: CurvedAnimation(
                parent: anim,
                curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.05),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.68, end: 1.0).animate(curved),
                  alignment: topLeft.dx > screenSize.width * 0.5
                      ? Alignment.topRight
                      : Alignment.topLeft,
                  child: Material(
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.50 : 0.14),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
                        child: Container(
                          decoration: BoxDecoration(
                            color: glassBg,
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: glassBorder, width: 1.0),
                          ),
                            child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (quickSegments != null &&
                                  quickSegments.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Container(
                                    height: 36,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white.withValues(alpha: 0.08)
                                          : Colors.black.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      children: quickSegments.map((seg) {
                                        return Expanded(
                                          child: Tooltip(
                                            message: seg.tooltip,
                                            child: GestureDetector(
                                              onTap: () {
                                                Navigator.of(ctx).pop();
                                                seg.onTap();
                                              },
                                              behavior: HitTestBehavior.opaque,
                                              child: Container(
                                                height: 30,
                                                decoration: BoxDecoration(
                                                  color: seg.selected
                                                      ? (isDark
                                                          ? Colors.white
                                                              .withValues(
                                                                  alpha: 0.16)
                                                          : Colors.white)
                                                      : Colors.transparent,
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                  boxShadow: seg.selected
                                                      ? [
                                                          BoxShadow(
                                                            color: Colors.black
                                                                .withValues(
                                                                    alpha: 0.08),
                                                            blurRadius: 6,
                                                            offset:
                                                                const Offset(0, 1),
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                                child: Icon(
                                                  seg.icon,
                                                  size: 16,
                                                  color: seg.selected
                                                      ? p.textPrimary
                                                      : p.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                Divider(
                                    height: 0.5,
                                    thickness: 0.5,
                                    color: p.borderSoft),
                              ],
                              ...List.generate(actions.length, (i) {
                                final item = actions[i];
                                final fg = item.isDisabled
                                    ? p.textMuted
                                    : (item.isDestructive
                                        ? destructiveRed
                                        : p.textPrimary);
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: item.isDisabled
                                          ? null
                                          : () {
                                              Navigator.of(ctx).pop();
                                              item.onTap();
                                            },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(item.icon, size: 18, color: fg),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.label,
                                                    style: GoogleFonts.inter(
                                                      color: fg,
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                  ),
                                                  if (item.subtitle != null)
                                                    Text(
                                                      item.subtitle!,
                                                      style: GoogleFonts.inter(
                                                        color: p.textMuted,
                                                        fontSize: 11.5,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            if (item.hasChevron)
                                              Icon(
                                                Icons.chevron_right_rounded,
                                                size: 18,
                                                color: p.textMuted,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < actions.length - 1)
                                      Divider(
                                        height: 0.5,
                                        thickness: 0.5,
                                        indent: 16,
                                        endIndent: 16,
                                        color: p.borderSoft,
                                      ),
                                  ],
                                );
                              }),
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
          ),
        ],
      );
    },
  );
}

/// Circular 3-dots (`...`) glassmorphic button matching iOS Pages 1, 3, 8, 9, 11.
class IosMoreButton extends StatelessWidget {
  final List<IosMenuQuickSegment> Function(BuildContext context)?
      quickSegmentsBuilder;
  final List<IosMenuAction> Function(BuildContext context) actionsBuilder;
  final double size;
  final String tooltip;

  const IosMoreButton({
    super.key,
    this.quickSegmentsBuilder,
    required this.actionsBuilder,
    this.size = 40,
    this.tooltip = 'More Actions',
  });

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (btnCtx) => CircleIconButton(
        icon: Icons.more_horiz_rounded,
        size: size,
        tooltip: tooltip,
        onTap: () => showIosPopoverMenu(
          anchorContext: btnCtx,
          quickSegments: quickSegmentsBuilder?.call(btnCtx),
          actions: actionsBuilder(btnCtx),
        ),
      ),
    );
  }
}

/// Soft rounded pill button matching `Edit`, `Create`, `Add Photo`, `Today`.
class IosPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? textColor;
  final Color? backgroundColor;

  const IosPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.textColor,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : const Color(0xFFE5E5EA).withValues(alpha: 0.85));
    return IosPressScale(
      onTap: onTap,
      pressedScale: 0.94,
      withHaptic: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: textColor ?? p.accentDark),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GoogleFonts.inter(
                color: textColor ?? p.accentDark,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// iOS rounded-square squircle icon badge (Pages 4, 5, 6).
class IosSquircleIcon extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;

  const IosSquircleIcon({
    super.key,
    required this.icon,
    required this.backgroundColor,
    this.iconColor = Colors.white,
    this.size = 30,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: iconColor, size: size * 0.58),
    );
  }
}

/// iOS inset grouped section container with automatic hairline dividers (Pages 2, 4, 6, 7, 10).
class IosGroupedSection extends StatelessWidget {
  final String? title;
  final String? footer;
  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsetsGeometry? margin;
  final int appearIndex;

  const IosGroupedSection({
    super.key,
    this.title,
    this.footer,
    required this.children,
    this.dividerIndent = 16,
    this.margin,
    this.appearIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IosAppear(
      index: appearIndex,
      child: Container(
        margin: margin,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Padding(
                padding: const EdgeInsets.only(left: 14, bottom: 8),
                child: Text(
                  title!,
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            Container(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.borderSoft, width: 1.0),
                boxShadow: p.cardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (int i = 0; i < children.length; i++) ...[
                    children[i],
                    if (i < children.length - 1)
                      Divider(
                        height: 0.6,
                        thickness: 0.6,
                        indent: dividerIndent,
                        color: p.borderSoft,
                      ),
                  ],
                ],
              ),
            ),
            if (footer != null) ...[
              Padding(
                padding: const EdgeInsets.only(left: 14, right: 14, top: 8),
                child: Text(
                  footer!,
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// iOS grouped list row matching Pages 2, 4, 6, 7, 10.
class IosListRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailing;
  final bool showChevron;
  final Color? titleColor;
  final VoidCallback? onTap;

  const IosListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailing,
    this.showChevron = false,
    this.titleColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        color: titleColor ?? p.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: GoogleFonts.inter(
                          color: p.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    trailingText!,
                    style: GoogleFonts.inter(
                      color: p.textMuted,
                      fontSize: 14,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: p.textMuted,
                  size: 19,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// iOS modal form top bar with circular `X` (close), centered title or segmented pill,
/// and circular `✓` (confirm) matching Pages 2, 10, 14, 15.
class IosFormHeader extends StatelessWidget {
  final String? title;
  final Widget? centerWidget;
  final VoidCallback onCancel;
  final VoidCallback? onConfirm;
  final bool isSaving;

  const IosFormHeader({
    super.key,
    this.title,
    this.centerWidget,
    required this.onCancel,
    this.onConfirm,
    this.isSaving = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bool canSave = onConfirm != null && !isSaving;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CircleIconButton(
            icon: Icons.close_rounded,
            size: 40,
            tooltip: 'Cancel',
            onTap: onCancel,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: centerWidget ??
                Text(
                  title ?? '',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                  ),
                ),
          ),
          const SizedBox(width: 10),
          isSaving
              ? Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.borderSoft),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.iosBlue,
                  ),
                )
              : CircleIconButton(
                  icon: Icons.check_rounded,
                  size: 40,
                  tooltip: 'Save',
                  fillColor: canSave ? p.accentDark : null,
                  iconColor: canSave ? p.accentDarkFg : p.textMuted,
                  useGlass: !canSave,
                  onTap: onConfirm,
                ),
        ],
      ),
    );
  }
}

/// iOS frosted pill segmented switcher matching Pages 14 & 15 (`Event | Reminder`).
class IosSegmentedControl<T> extends StatelessWidget {
  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const IosSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : const Color(0xFFE5E5EA).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final isSel = opt.value == selected;
          return GestureDetector(
            onTap: () {
              if (!isSel) HapticFeedback.selectionClick();
              onChanged(opt.value);
            },
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: LitOpsTokens.iosSpringCurve,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSel ? p.card : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: isSel
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedScale(
                scale: isSel ? 1.0 : 0.96,
                duration: const Duration(milliseconds: 200),
                curve: LitOpsTokens.iosSpringCurve,
                child: Text(
                  opt.label,
                  style: GoogleFonts.inter(
                    color: isSel ? p.textPrimary : p.textSecondary,
                    fontSize: 13,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// iOS UIKit-style large navigation header (`30sp` bold tight-tracked display title).
class IosLargeTitleHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const IosLargeTitleHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = Responsive(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(r.w(4), r.h(2), r.w(4), r.h(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontSize: r.sp(30),
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.85,
                    height: 1.08,
                  ),
                ),
                if (subtitle != null) ...[
                  SizedBox(height: r.h(4)),
                  Text(
                    subtitle!,
                    style: GoogleFonts.inter(
                      color: p.textSecondary,
                      fontSize: r.sp(13),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Native iOS frosted `CupertinoDatePicker` wheel sheet.
Future<DateTime?> showIosDatePickerSheet({
  required BuildContext context,
  DateTime? initialDate,
  DateTime? minimumDate,
  DateTime? maximumDate,
  String title = 'Select Date',
}) async {
  HapticFeedback.selectionClick();
  final DateTime min = minimumDate ?? DateTime(1980, 1, 1);
  final DateTime max = maximumDate ?? DateTime(2035, 12, 31);
  DateTime current = initialDate ?? DateTime.now();
  if (current.isBefore(min)) current = min;
  if (current.isAfter(max)) current = max;

  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final glassBg = isDark
          ? const Color(0xFF1F1F25).withValues(alpha: 0.90)
          : Colors.white.withValues(alpha: 0.92);
      final bottomPad = MediaQuery.of(ctx).padding.bottom;

      return Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
            child: Container(
              padding: EdgeInsets.only(bottom: bottomPad + 10),
              decoration: BoxDecoration(
                color: glassBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.92),
                    width: 1.0,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    decoration: BoxDecoration(
                      color: p.textMuted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IosPillButton(
                          label: 'Cancel',
                          textColor: p.textSecondary,
                          onTap: () => Navigator.of(ctx).pop(),
                        ),
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        IosPillButton(
                          label: 'Done',
                          textColor: p.accentDarkFg,
                          backgroundColor: p.accentDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(ctx).pop(current);
                          },
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 0.6, thickness: 0.6, color: p.borderSoft),
                  SizedBox(
                    height: 216,
                    child: CupertinoTheme(
                      data: CupertinoThemeData(
                        brightness:
                            isDark ? Brightness.dark : Brightness.light,
                        textTheme: CupertinoTextThemeData(
                          dateTimePickerTextStyle: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.date,
                        initialDateTime: current,
                        minimumDate: min,
                        maximumDate: max,
                        onDateTimeChanged: (dt) => current = dt,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Native iOS frosted `CupertinoDatePicker` time wheel sheet.
Future<TimeOfDay?> showIosTimePickerSheet({
  required BuildContext context,
  TimeOfDay? initialTime,
  String title = 'Select Time',
}) async {
  HapticFeedback.selectionClick();
  final now = DateTime.now();
  final init = initialTime ?? TimeOfDay.now();
  DateTime current =
      DateTime(now.year, now.month, now.day, init.hour, init.minute);

  return showCupertinoModalPopup<TimeOfDay>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final glassBg = isDark
          ? const Color(0xFF1F1F25).withValues(alpha: 0.90)
          : Colors.white.withValues(alpha: 0.92);
      final bottomPad = MediaQuery.of(ctx).padding.bottom;

      return Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
            child: Container(
              padding: EdgeInsets.only(bottom: bottomPad + 10),
              decoration: BoxDecoration(
                color: glassBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.92),
                    width: 1.0,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 10, bottom: 8),
                    decoration: BoxDecoration(
                      color: p.textMuted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IosPillButton(
                          label: 'Cancel',
                          textColor: p.textSecondary,
                          onTap: () => Navigator.of(ctx).pop(),
                        ),
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        IosPillButton(
                          label: 'Done',
                          textColor: p.accentDarkFg,
                          backgroundColor: p.accentDark,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(ctx).pop(
                              TimeOfDay(
                                hour: current.hour,
                                minute: current.minute,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 0.6, thickness: 0.6, color: p.borderSoft),
                  SizedBox(
                    height: 216,
                    child: CupertinoTheme(
                      data: CupertinoThemeData(
                        brightness:
                            isDark ? Brightness.dark : Brightness.light,
                        textTheme: CupertinoTextThemeData(
                          dateTimePickerTextStyle: GoogleFonts.inter(
                            color: p.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.time,
                        initialDateTime: current,
                        onDateTimeChanged: (dt) => current = dt,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class IosActionSheetOption<T> {
  final T value;
  final String label;
  final IconData? icon;
  final bool isDestructive;
  final bool isSelected;

  const IosActionSheetOption({
    required this.value,
    required this.label,
    this.icon,
    this.isDestructive = false,
    this.isSelected = false,
  });
}

/// Native iOS frosted UIAlertController action sheet with floating Cancel card.
Future<T?> showIosActionSheet<T>({
  required BuildContext context,
  String? title,
  String? message,
  required List<IosActionSheetOption<T>> options,
  String cancelLabel = 'Cancel',
}) {
  HapticFeedback.lightImpact();
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final sheetBg = isDark
          ? const Color(0xFF26262C).withValues(alpha: 0.88)
          : Colors.white.withValues(alpha: 0.90);
      final glassBorder = isDark
          ? Colors.white.withValues(alpha: 0.16)
          : Colors.white.withValues(alpha: 0.94);
      final destructiveRed = isDark
          ? LitOpsTokens.iosDestructiveRedDark
          : LitOpsTokens.iosDestructiveRed;
      final bottomPad = MediaQuery.of(ctx).padding.bottom;

      return Material(
        color: Colors.transparent,
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomPad + 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
                  child: Container(
                    decoration: BoxDecoration(
                      color: sheetBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: glassBorder, width: 1.0),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (title != null || message != null) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                            child: Column(
                              children: [
                                if (title != null)
                                  Text(
                                    title,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      color: p.textSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (message != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    message,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      color: p.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Divider(height: 0.5, thickness: 0.5, color: p.borderSoft),
                        ],
                        for (int i = 0; i < options.length; i++) ...[
                          InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(ctx).pop(options[i].value);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 15,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (options[i].icon != null) ...[
                                    Icon(
                                      options[i].icon,
                                      size: 19,
                                      color: options[i].isDestructive
                                          ? destructiveRed
                                          : p.iosBlue,
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Text(
                                    options[i].label,
                                    style: GoogleFonts.inter(
                                      color: options[i].isDestructive
                                          ? destructiveRed
                                          : p.iosBlue,
                                      fontSize: 17,
                                      fontWeight: options[i].isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      letterSpacing: -0.25,
                                    ),
                                  ),
                                  if (options[i].isSelected) ...[
                                    const SizedBox(width: 8),
                                    Icon(Icons.check_rounded,
                                        size: 18, color: p.iosBlue),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (i < options.length - 1)
                            Divider(
                              height: 0.5,
                              thickness: 0.5,
                              color: p.borderSoft,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              IosPressScale(
                onTap: () => Navigator.of(ctx).pop(),
                pressedScale: 0.97,
                withHaptic: true,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: LitOpsTokens.glassFrost, sigmaY: LitOpsTokens.glassFrost),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      decoration: BoxDecoration(
                        color: sheetBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: glassBorder, width: 1.0),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        cancelLabel,
                        style: GoogleFonts.inter(
                          color: p.iosBlue,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.25,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
