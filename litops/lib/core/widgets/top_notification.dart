import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/litops_tokens.dart';

/// All toast notification types requested:
/// processing, success, failed, warning, loading, completed, updating, result, info
enum ToastType {
  processing,
  loading,
  updating,
  success,
  completed,
  failed,
  error,
  warning,
  result,
  info,
}

// Backwards compatibility alias
typedef NotificationType = ToastType;

class NotificationData {
  final String id;
  final String? title;
  final String message;
  final ToastType type;
  final Duration duration;
  final double? progress; // null = indeterminate spinner, 0.0..1.0 = determinate
  final VoidCallback? onTap;
  final IconData? customIcon;
  final String? actionLabel;
  final VoidCallback? onAction;

  NotificationData({
    required this.id,
    this.title,
    required this.message,
    this.type = ToastType.info,
    this.duration = const Duration(seconds: 4),
    this.progress,
    this.onTap,
    this.customIcon,
    this.actionLabel,
    this.onAction,
  });

  NotificationData copyWith({
    String? title,
    String? message,
    ToastType? type,
    Duration? duration,
    double? progress,
    bool clearProgress = false,
    VoidCallback? onTap,
    IconData? customIcon,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return NotificationData(
      id: id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      duration: duration ?? this.duration,
      progress: clearProgress ? null : (progress ?? this.progress),
      onTap: onTap ?? this.onTap,
      customIcon: customIcon ?? this.customIcon,
      actionLabel: actionLabel ?? this.actionLabel,
      onAction: onAction ?? this.onAction,
    );
  }
}

// Provider to manage toast notifications across the entire app
final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, List<NotificationData>>((ref) {
  return NotificationsNotifier();
});

class NotificationsNotifier extends StateNotifier<List<NotificationData>> {
  static NotificationsNotifier? _globalInstance;
  static int _seq = 0;

  NotificationsNotifier() : super([]) {
    _globalInstance = this;
  }

  static String _nextId() {
    _seq++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_seq';
  }

  String showNotification({
    String? id,
    String? title,
    required String message,
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 4),
    double? progress,
    VoidCallback? onTap,
    IconData? customIcon,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final resolvedId = id ?? _nextId();
    final notification = NotificationData(
      id: resolvedId,
      title: title,
      message: message,
      type: type,
      duration: duration,
      progress: progress,
      onTap: onTap,
      customIcon: customIcon,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    state = [...state, notification];
    return resolvedId;
  }

  void updateNotification(
    String id, {
    String? title,
    String? message,
    ToastType? type,
    Duration? duration,
    double? progress,
    bool clearProgress = false,
    IconData? customIcon,
  }) {
    final idx = state.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final updated = state[idx].copyWith(
      title: title,
      message: message,
      type: type,
      duration: duration,
      progress: progress,
      clearProgress: clearProgress,
      customIcon: customIcon,
    );
    final next = [...state];
    next[idx] = updated;
    state = next;
  }

  void hideNotification(String id) {
    state = state.where((n) => n.id != id).toList();
  }

  /// Remove any pinned/active loading, processing, or updating pills.
  void clearActiveToasts() {
    state = state
        .where((n) =>
            n.type != ToastType.processing &&
            n.type != ToastType.loading &&
            n.type != ToastType.updating)
        .toList();
  }

  static String postGlobal({
    String? id,
    String? title,
    required String message,
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 4),
    double? progress,
    VoidCallback? onTap,
    IconData? customIcon,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (_globalInstance == null) {
      return id ?? _nextId();
    }
    return _globalInstance!.showNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      duration: duration,
      progress: progress,
      onTap: onTap,
      customIcon: customIcon,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void updateGlobal(
    String id, {
    String? title,
    String? message,
    ToastType? type,
    Duration? duration,
    double? progress,
    bool clearProgress = false,
    IconData? customIcon,
  }) {
    _globalInstance?.updateNotification(
      id,
      title: title,
      message: message,
      type: type,
      duration: duration,
      progress: progress,
      clearProgress: clearProgress,
      customIcon: customIcon,
    );
  }

  static void hideGlobal(String id) {
    _globalInstance?.hideNotification(id);
  }

  static void clearActiveGlobal() {
    _globalInstance?.clearActiveToasts();
  }
}

/// Unified AppToast helper class providing clean, expressive Dynamic Island pills
/// with live processing/progress -> completed in-place morphing.
class AppToast {
  static String show(
    BuildContext? context,
    String message, {
    String? title,
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 4),
    double? progress,
    VoidCallback? onTap,
    IconData? customIcon,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return showTopNotification(
      context,
      message,
      title: title,
      type: type,
      duration: duration,
      progress: progress,
      onTap: onTap,
      customIcon: customIcon,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Start a persistent live-activity pill in a processing/loading state.
  /// Update it with [updateProgress] and complete it with [finishTask].
  static String startTask(
    BuildContext? context,
    String message, {
    String? title,
    ToastType type = ToastType.processing,
    double? progress,
  }) {
    return show(
      context,
      message,
      title: title ?? (type == ToastType.loading ? 'Loading...' : 'Processing...'),
      type: type,
      progress: progress,
      duration: Duration.zero, // Stays pinned until finishTask / dismiss
    );
  }

  /// Update message and/or determinate progress (0.0..1.0) on a live pill.
  static void updateProgress(
    String id, {
    String? title,
    String? message,
    double? progress,
    ToastType? type,
  }) {
    NotificationsNotifier.updateGlobal(
      id,
      title: title,
      message: message,
      progress: progress,
      type: type,
    );
  }

  /// Morph a live processing pill in-place into its final status and auto-dismiss.
  static void finishTask(
    String id,
    String message, {
    String? title,
    ToastType type = ToastType.success,
    Duration duration = const Duration(seconds: 3),
  }) {
    NotificationsNotifier.updateGlobal(
      id,
      title: title ??
          (type == ToastType.success || type == ToastType.completed
              ? 'Done'
              : type == ToastType.warning
                  ? 'Warning'
                  : 'Failed'),
      message: message,
      type: type,
      duration: duration,
      clearProgress: true,
    );
  }

  /// Dismiss a live pill immediately without showing a completion state.
  static void dismiss(String id) {
    NotificationsNotifier.hideGlobal(id);
  }

  /// Run an async task while displaying a live Dynamic Island processing pill
  /// that automatically morphs in-place to success or error on completion.
  static Future<T> runWithProgress<T>(
    BuildContext? context, {
    required Future<T> Function(void Function(double? progress, String? message) onProgress) action,
    String loadingTitle = 'Processing...',
    String loadingMessage = 'Please wait',
    String successTitle = 'Success',
    String Function(T result)? successMessage,
    String errorTitle = 'Failed',
    String Function(Object error)? errorMessage,
    ToastType loadingType = ToastType.processing,
  }) async {
    final id = startTask(
      context,
      loadingMessage,
      title: loadingTitle,
      type: loadingType,
    );
    try {
      final result = await action((progress, msg) {
        updateProgress(id, progress: progress, message: msg);
      });
      finishTask(
        id,
        successMessage != null ? successMessage(result) : 'Completed',
        title: successTitle,
        type: ToastType.success,
      );
      return result;
    } catch (e) {
      finishTask(
        id,
        errorMessage != null ? errorMessage(e) : e.toString(),
        title: errorTitle,
        type: ToastType.failed,
        duration: const Duration(seconds: 4),
      );
      rethrow;
    }
  }

  /// 1. Processing toast
  static String processing(BuildContext? context, String message,
          {String? title, Duration? duration, double? progress}) =>
      show(context, message,
          title: title ?? 'Processing...',
          type: ToastType.processing,
          progress: progress,
          duration: duration ?? const Duration(seconds: 4));

  /// 2. Loading toast
  static String loading(BuildContext? context, String message,
          {String? title, Duration? duration, double? progress}) =>
      show(context, message,
          title: title ?? 'Loading...',
          type: ToastType.loading,
          progress: progress,
          duration: duration ?? const Duration(seconds: 4));

  /// 3. Updating toast
  static String updating(BuildContext? context, String message,
          {String? title, Duration? duration, double? progress}) =>
      show(context, message,
          title: title ?? 'Updating...',
          type: ToastType.updating,
          progress: progress,
          duration: duration ?? const Duration(seconds: 4));

  /// 4. Success toast (emerald checkmark)
  static String success(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? 'Success',
          type: ToastType.success,
          duration: duration ?? const Duration(seconds: 4));

  /// 5. Completed toast (vibrant completion checkmark)
  static String completed(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? 'Completed',
          type: ToastType.completed,
          duration: duration ?? const Duration(seconds: 4));

  /// 6. Failed toast (coral error indicator)
  static String failed(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? 'Failed',
          type: ToastType.failed,
          duration: duration ?? const Duration(seconds: 4));

  /// 7. Error alias
  static String error(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      failed(context, message, title: title ?? 'Error', duration: duration);

  /// 8. Warning toast (amber warning triangle)
  static String warning(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? 'Warning',
          type: ToastType.warning,
          duration: duration ?? const Duration(seconds: 4));

  /// 9. Result toast (trophy badge)
  static String result(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? '🏆 Results Published',
          type: ToastType.result,
          duration: duration ?? const Duration(seconds: 5));

  /// 10. Info toast
  static String info(BuildContext? context, String message,
          {String? title, Duration? duration}) =>
      show(context, message,
          title: title ?? 'Notice',
          type: ToastType.info,
          duration: duration ?? const Duration(seconds: 4));
}

/// Helper function to show notifications easily (backwards compatible)
String showTopNotification(
  BuildContext? context,
  String message, {
  String? title,
  ToastType type = ToastType.info,
  Duration duration = const Duration(seconds: 4),
  double? progress,
  VoidCallback? onTap,
  IconData? customIcon,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (context != null) {
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      return container.read(notificationsProvider.notifier).showNotification(
            title: title,
            message: message,
            type: type,
            duration: duration,
            progress: progress,
            onTap: onTap,
            customIcon: customIcon,
            actionLabel: actionLabel,
            onAction: onAction,
          );
    } catch (_) {}
  }

  return NotificationsNotifier.postGlobal(
    title: title,
    message: message,
    type: type,
    duration: duration,
    progress: progress,
    onTap: onTap,
    customIcon: customIcon,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// TopNotificationWidget mounted at MaterialApp root builder.
/// Renders in-app notifications as stacked floating iOS Dynamic Island pills.
class TopNotificationWidget extends ConsumerWidget {
  const TopNotificationWidget({super.key});

  static const int _maxVisibleStack = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);

    if (notifications.isEmpty) {
      return const SizedBox.shrink();
    }

    // Show newest on top (depth 0), older cards peeking slightly beneath.
    final visible = notifications.length > _maxVisibleStack
        ? notifications.sublist(notifications.length - _maxVisibleStack)
        : notifications;
    final count = visible.length;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 6, left: 16, right: 16),
            child: SizedBox(
              height: 112,
              child: Stack(
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none,
                children: List.generate(count, (i) {
                  final notification = visible[i];
                  // depth 0 = newest (front), 1 = behind, 2 = furthest back
                  final depth = (count - 1) - i;
                  final double scale = (1.0 - depth * 0.05).clamp(0.85, 1.0);
                  final double opacity = (1.0 - depth * 0.22).clamp(0.45, 1.0);
                  final double topOffset = depth * 9.0;

                  return AnimatedPositioned(
                    key: Key('stack_${notification.id}'),
                    duration: const Duration(milliseconds: 280),
                    curve: LitOpsTokens.iosSpringCurve,
                    top: topOffset,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: depth > 0,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 280),
                        curve: LitOpsTokens.iosSpringCurve,
                        scale: scale,
                        alignment: Alignment.topCenter,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 220),
                          opacity: opacity,
                          child: NotificationItem(
                            key: Key(notification.id),
                            notification: notification,
                            onDismiss: () => ref
                                .read(notificationsProvider.notifier)
                                .hideNotification(notification.id),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NotificationItem extends StatefulWidget {
  final NotificationData notification;
  final VoidCallback onDismiss;

  const NotificationItem({
    super.key,
    required this.notification,
    required this.onDismiss,
  });

  @override
  State<NotificationItem> createState() => _NotificationItemState();
}

class _NotificationItemState extends State<NotificationItem>
    with TickerProviderStateMixin {
  late AnimationController _entryController;
  AnimationController? _spinController;
  late Animation<double> _expandX;
  late Animation<double> _expandY;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  Timer? _timer;
  bool _isDismissing = false;

  bool _isActiveType(ToastType type) =>
      type == ToastType.processing ||
      type == ToastType.loading ||
      type == ToastType.updating;

  bool get _isSpinning => _isActiveType(widget.notification.type);

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 240),
      vsync: this,
    );

    final spring = CurvedAnimation(
      parent: _entryController,
      curve: LitOpsTokens.iosPopCurve,
      reverseCurve: Curves.easeInCubic,
    );

    _expandX = Tween<double>(begin: 0.34, end: 1.0).animate(spring);
    _expandY = Tween<double>(begin: 0.68, end: 1.0).animate(spring);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.45),
      end: Offset.zero,
    ).animate(spring);
    _fadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    _syncSpinner();
    HapticFeedback.lightImpact();
    _entryController.forward();
    _scheduleDismissTimer();
  }

  @override
  void didUpdateWidget(covariant NotificationItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSpinner();

    final transitionedToFinal = _isActiveType(oldWidget.notification.type) &&
        !_isActiveType(widget.notification.type);
    final durationChanged =
        oldWidget.notification.duration != widget.notification.duration;

    if (transitionedToFinal) {
      if (widget.notification.type == ToastType.success ||
          widget.notification.type == ToastType.completed) {
        HapticFeedback.mediumImpact();
      } else if (widget.notification.type == ToastType.failed ||
          widget.notification.type == ToastType.error) {
        HapticFeedback.heavyImpact();
      }
      _scheduleDismissTimer();
    } else if (durationChanged) {
      _scheduleDismissTimer();
    }
  }

  void _syncSpinner() {
    if (_isSpinning) {
      if (_spinController == null) {
        _spinController = AnimationController(
          duration: const Duration(milliseconds: 1050),
          vsync: this,
        )..repeat();
      } else if (!_spinController!.isAnimating) {
        _spinController!.repeat();
      }
    } else {
      _spinController?.stop();
    }
  }

  void _scheduleDismissTimer() {
    _timer?.cancel();
    final d = widget.notification.duration;
    if (d.inMilliseconds > 0) {
      _timer = Timer(d, () {
        if (mounted) _dismiss();
      });
    }
  }

  void _dismiss() {
    if (_isDismissing) return;
    _isDismissing = true;
    _timer?.cancel();
    _entryController.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _entryController.dispose();
    _spinController?.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Color _getAccentColor(ToastType type) {
    switch (type) {
      case ToastType.processing:
      case ToastType.loading:
        return const Color(0xFFFFFFFF);
      case ToastType.result:
        return const Color(0xFFFFD60A); // iOS System Yellow
      case ToastType.updating:
      case ToastType.warning:
        return const Color(0xFFFF9F0A); // iOS System Orange
      case ToastType.success:
      case ToastType.completed:
        return LitOpsTokens.iosGreenDark;
      case ToastType.failed:
      case ToastType.error:
        return LitOpsTokens.iosDestructiveRedDark;
      case ToastType.info:
        return const Color(0xFFF5F5F7);
    }
  }

  Widget _buildIcon(ToastType type, Color accentColor, double? progress) {
    if (widget.notification.customIcon != null && !_isActiveType(type)) {
      return Icon(widget.notification.customIcon, color: accentColor, size: 16);
    }

    switch (type) {
      case ToastType.processing:
      case ToastType.loading:
      case ToastType.updating:
        if (progress != null) {
          return SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              strokeWidth: 2.1,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          );
        }
        return CupertinoActivityIndicator(
          radius: 7.5,
          color: accentColor,
        );

      case ToastType.success:
        return Icon(Icons.check_rounded, color: accentColor, size: 16);

      case ToastType.completed:
        return Icon(Icons.task_alt_rounded, color: accentColor, size: 16);

      case ToastType.failed:
      case ToastType.error:
        return Icon(Icons.close_rounded, color: accentColor, size: 16);

      case ToastType.warning:
        return Icon(Icons.priority_high_rounded, color: accentColor, size: 16);

      case ToastType.result:
        return Icon(Icons.emoji_events_rounded, color: accentColor, size: 16);

      case ToastType.info:
        return Icon(Icons.info_rounded, color: accentColor, size: 16);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.notification.type;
    final progress = widget.notification.progress;
    final isActive = _isActiveType(type);
    final accentColor = _getAccentColor(type);
    final isDark = LitThemeState.isDark;
    final hasTitle = widget.notification.title != null &&
        widget.notification.title!.trim().isNotEmpty;
    final hasAction = widget.notification.actionLabel != null &&
        widget.notification.actionLabel!.trim().isNotEmpty;
    final progressPct =
        progress != null ? (progress.clamp(0.0, 1.0) * 100).round() : null;

    return Align(
      alignment: Alignment.topCenter,
      child: Dismissible(
        key: Key('dismiss_${widget.notification.id}'),
        direction: DismissDirection.up,
        onDismissed: (_) {
          _timer?.cancel();
          widget.onDismiss();
        },
        child: SlideTransition(
          position: _slideAnimation,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: AnimatedBuilder(
              animation: _entryController,
              builder: (context, child) {
                return Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.diagonal3Values(
                    _expandX.value,
                    _expandY.value,
                    1.0,
                  ),
                  child: child,
                );
              },
              child: GestureDetector(
                onTap: () {
                  if (widget.notification.onTap != null) {
                    widget.notification.onTap!();
                    _dismiss();
                  } else if (!isActive) {
                    _dismiss();
                  }
                },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: LitOpsTokens.iosSpringCurve,
                  margin: const EdgeInsets.only(bottom: 8),
                  constraints: const BoxConstraints(
                    minWidth: 184,
                    maxWidth: 368,
                  ),
                  decoration: BoxDecoration(
                    // Authentic iOS Dynamic Island obsidian black pill
                    color: const Color(0xFF000000),
                    borderRadius: BorderRadius.circular(
                      hasTitle || hasAction || isActive ? 28 : 999,
                    ),
                    border: Border.all(
                      color: isActive
                          ? Colors.white.withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: isDark ? 0.16 : 0.10),
                      width: 0.9,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.65 : 0.28),
                        blurRadius: 24,
                        spreadRadius: 0,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: hasTitle || hasAction ? 10 : 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Left circular glowing status glyph / live progress ring
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accentColor.withValues(
                                  alpha: isActive ? 0.12 : 0.20,
                                ),
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) =>
                                    ScaleTransition(
                                  scale: anim,
                                  child: FadeTransition(
                                      opacity: anim, child: child),
                                ),
                                child: KeyedSubtree(
                                  key: ValueKey(
                                      '${type.name}_${progressPct ?? -1}'),
                                  child:
                                      _buildIcon(type, accentColor, progress),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Center concise title + message
                            Flexible(
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: LitOpsTokens.iosSpringCurve,
                                alignment: Alignment.centerLeft,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (hasTitle)
                                      Text(
                                        widget.notification.title!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.25,
                                          height: 1.15,
                                        ),
                                      ),
                                    if (hasTitle) const SizedBox(height: 1.5),
                                    Text(
                                      widget.notification.message,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        color: hasTitle
                                            ? const Color(0xFFD1D1D6)
                                            : Colors.white,
                                        fontSize: hasTitle ? 11.5 : 12.5,
                                        fontWeight: hasTitle
                                            ? FontWeight.w500
                                            : FontWeight.w600,
                                        letterSpacing: -0.15,
                                        height: 1.22,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Right trailing: percentage badge when determinate, action pill, or live dot
                            if (hasAction)
                              GestureDetector(
                                onTap: () {
                                  widget.notification.onAction?.call();
                                  _dismiss();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    widget.notification.actionLabel!,
                                    style: GoogleFonts.inter(
                                      color: accentColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                              )
                            else if (isActive && progressPct != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$progressPct%',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              )
                            else if (isActive)
                              const SizedBox(width: 4)
                            else
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accentColor,
                                  boxShadow: [
                                    BoxShadow(
                                      color: accentColor.withValues(alpha: 0.55),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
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
