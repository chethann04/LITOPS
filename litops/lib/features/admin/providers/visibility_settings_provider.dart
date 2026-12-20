import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../auth/providers/auth_settings_provider.dart';

/// Super-Admin-controlled visibility flags scoped per academic year (1..4).
/// Stored in the existing `app_settings` table as `vis_y{year}_{flag}` so no
/// new database table or migration is required.
class DashboardVisibility {
  final bool showStatsStrip;
  final bool showQuickServices;
  final bool showOngoingEvents;
  final bool showAssignedEvents;
  final bool showLiveStandings;
  final bool showRulebook;

  // Individual Quick Service tiles
  final bool showServiceScanQr;
  final bool showServiceEvents;
  final bool showServiceAssignCrew;
  final bool showServiceStudents;
  final bool showServiceResults;
  final bool showServiceAnalytics;

  // Bottom Navigation Bar items
  final bool showNavEvents;
  final bool showNavLeaderboard;
  final bool showNavFab;

  const DashboardVisibility({
    this.showStatsStrip = true,
    this.showQuickServices = true,
    this.showOngoingEvents = true,
    this.showAssignedEvents = true,
    this.showLiveStandings = true,
    this.showRulebook = true,
    this.showServiceScanQr = true,
    this.showServiceEvents = true,
    this.showServiceAssignCrew = true,
    this.showServiceStudents = true,
    this.showServiceResults = true,
    this.showServiceAnalytics = true,
    this.showNavEvents = true,
    this.showNavLeaderboard = true,
    this.showNavFab = true,
  });

  static const String kShowStatsStrip = 'dash_show_stats_strip';
  static const String kShowQuickServices = 'dash_show_quick_services';
  static const String kShowOngoingEvents = 'dash_show_ongoing_events';
  static const String kShowAssignedEvents = 'dash_show_assigned_events';
  static const String kShowLiveStandings = 'dash_show_live_standings';
  static const String kShowRulebook = 'dash_show_rulebook';

  static const String kServiceScanQr = 'svc_show_scan_qr';
  static const String kServiceEvents = 'svc_show_events';
  static const String kServiceAssignCrew = 'svc_show_assign_crew';
  static const String kServiceStudents = 'svc_show_students';
  static const String kServiceResults = 'svc_show_results';
  static const String kServiceAnalytics = 'svc_show_analytics';

  static const String kNavEvents = 'nav_show_events';
  static const String kNavLeaderboard = 'nav_show_leaderboard';
  static const String kNavFab = 'nav_show_fab';

  static const List<String> allKeys = [
    kShowStatsStrip,
    kShowQuickServices,
    kShowOngoingEvents,
    kShowAssignedEvents,
    kShowLiveStandings,
    kShowRulebook,
    kServiceScanQr,
    kServiceEvents,
    kServiceAssignCrew,
    kServiceStudents,
    kServiceResults,
    kServiceAnalytics,
    kNavEvents,
    kNavLeaderboard,
    kNavFab,
  ];

  static String keyForYear(int year, String baseKey) {
    final safeYear = year.clamp(1, 4);
    return 'vis_y${safeYear}_$baseKey';
  }

  static String yearLabel(int year) {
    switch (year.clamp(1, 4)) {
      case 1:
        return '1st Year';
      case 2:
        return '2nd Year';
      case 3:
        return '3rd Year';
      case 4:
        return '4th Year';
      default:
        return 'Year $year';
    }
  }

  static bool _parseBool(Map<String, String> map, int? year, String baseKey) {
    if (year != null) {
      final yearKey = keyForYear(year, baseKey);
      if (map.containsKey(yearKey)) {
        return map[yearKey]!.trim().toLowerCase() != 'false';
      }
    }
    if (map.containsKey(baseKey)) {
      return map[baseKey]!.trim().toLowerCase() != 'false';
    }
    return true;
  }

  factory DashboardVisibility.fromRows(List<dynamic> rows, {int? year}) {
    final map = <String, String>{
      for (final row in rows)
        if (row['key'] is String && row['value'] != null)
          row['key'] as String: row['value'].toString(),
    };
    return DashboardVisibility(
      showStatsStrip: _parseBool(map, year, kShowStatsStrip),
      showQuickServices: _parseBool(map, year, kShowQuickServices),
      showOngoingEvents: _parseBool(map, year, kShowOngoingEvents),
      showAssignedEvents: _parseBool(map, year, kShowAssignedEvents),
      showLiveStandings: _parseBool(map, year, kShowLiveStandings),
      showRulebook: _parseBool(map, year, kShowRulebook),
      showServiceScanQr: _parseBool(map, year, kServiceScanQr),
      showServiceEvents: _parseBool(map, year, kServiceEvents),
      showServiceAssignCrew: _parseBool(map, year, kServiceAssignCrew),
      showServiceStudents: _parseBool(map, year, kServiceStudents),
      showServiceResults: _parseBool(map, year, kServiceResults),
      showServiceAnalytics: _parseBool(map, year, kServiceAnalytics),
      showNavEvents: _parseBool(map, year, kNavEvents),
      showNavLeaderboard: _parseBool(map, year, kNavLeaderboard),
      showNavFab: _parseBool(map, year, kNavFab),
    );
  }

  bool isNavVisible(String route) {
    switch (route) {
      case '/events':
        return showNavEvents;
      case '/leaderboard':
        return showNavLeaderboard;
      default:
        return true; // Always keep Home & Profile accessible
    }
  }

  bool isServiceVisible(String route) {
    switch (route) {
      case '/registration':
        return showServiceScanQr;
      case '/events':
        return showServiceEvents;
      case '/assignments':
        return showServiceAssignCrew;
      case '/students':
        return showServiceStudents;
      case '/results':
        return showServiceResults;
      case '/analytics':
        return showServiceAnalytics;
      default:
        return true;
    }
  }
}

/// Optional realtime invalidation stream (does NOT block REST fallback).
final _visibilityRealtimeProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  return SupabaseConfig.client
      .from(SupabaseTables.appSettings)
      .stream(primaryKey: ['key'])
      .handleError((e) => debugPrint('_visibilityRealtime error: $e'))
      .map((rows) => rows.cast<Map<String, dynamic>>());
});

/// Always fetches authoritative `app_settings` rows via REST so year-wise
/// visibility works reliably even if Supabase Realtime isn't enabled on the table.
final visibilitySettingsRowsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(_visibilityRealtimeProvider);
  try {
    final data =
        await SupabaseConfig.client.from(SupabaseTables.appSettings).select();
    return (data as List).cast<Map<String, dynamic>>();
  } catch (e) {
    debugPrint('Error fetching visibility settings: $e');
    return const [];
  }
});

/// Live global dashboard visibility (fallback when no year override is set).
final dashboardVisibilityProvider = Provider<DashboardVisibility>((ref) {
  final asyncRows = ref.watch(visibilitySettingsRowsProvider);
  return asyncRows.maybeWhen(
    data: (rows) => DashboardVisibility.fromRows(rows),
    orElse: () => const DashboardVisibility(),
  );
});

/// Live year-scoped dashboard visibility for academic years 1..4.
final yearVisibilityProvider =
    Provider.family<DashboardVisibility, int>((ref, year) {
  final asyncRows = ref.watch(visibilitySettingsRowsProvider);
  final safeYear = year.clamp(1, 4);
  return asyncRows.maybeWhen(
    data: (rows) => DashboardVisibility.fromRows(rows, year: safeYear),
    orElse: () => const DashboardVisibility(),
  );
});

Future<void> setYearVisibilityFlag(
  int year,
  String baseKey,
  bool visible,
) async {
  await upsertAppSetting(
    DashboardVisibility.keyForYear(year, baseKey),
    visible ? 'true' : 'false',
  );
}

Future<void> resetYearVisibilityFlags(int year) async {
  for (final baseKey in DashboardVisibility.allKeys) {
    await upsertAppSetting(
      DashboardVisibility.keyForYear(year, baseKey),
      'true',
    );
  }
}
