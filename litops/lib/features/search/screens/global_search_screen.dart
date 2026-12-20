import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/search_providers.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/utils/responsive.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchQuery = ref.watch(searchQueryProvider);
    final searchResultsAsync = ref.watch(globalSearchProvider);
    final historyAsync = ref.watch(searchHistoryProvider);
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Search Input Row
            _buildSearchBar(context),

            // Results or history
            Expanded(
              child: searchQuery.isEmpty
                  ? _buildSearchHistory(historyAsync)
                  : _buildSearchResults(searchResultsAsync),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          CircleIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.borderSoft),
                boxShadow: p.cardShadow,
              ),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                style: TextStyle(color: p.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Search USN, name, events, or teams...',
                  hintStyle: TextStyle(color: p.textMuted),
                  prefixIcon: Icon(Icons.search, color: p.textSecondary),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: p.textSecondary),
                          onPressed: () {
                            _searchCtrl.clear();
                            ref.read(searchQueryProvider.notifier).state = '';
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                onChanged: (val) {
                  ref.read(searchQueryProvider.notifier).state = val;
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchHistory(AsyncValue<List<SearchHistoryEntry>> historyAsync) {
    final p = context.palette;
    return historyAsync.when(
      data: (history) {
        if (history.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off_rounded, size: 64, color: p.textMuted),
                const SizedBox(height: 16),
                Text(
                  'Search Engine Ready',
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Type to search anything in LitOps',
                  style: TextStyle(color: p.textMuted, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Searches',
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(searchControllerProvider).clearHistory(),
                  child: Text('Clear All', style: TextStyle(color: p.redFg, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...history.map((entry) {
              return ListTile(
                onTap: () {
                  _searchCtrl.text = entry.query;
                  ref.read(searchQueryProvider.notifier).state = entry.query;
                },
                leading: Icon(Icons.history_rounded, color: p.textMuted),
                title: Text(entry.query, style: TextStyle(color: p.textPrimary)),
                trailing: Icon(Icons.north_west_rounded, color: p.textMuted, size: 18),
                contentPadding: EdgeInsets.zero,
              );
            }),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const SizedBox(),
    );
  }

  Widget _buildSearchResults(AsyncValue<List<SearchResult>> resultsAsync) {
    final p = context.palette;
    return resultsAsync.when(
      data: (results) {
        if (results.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sentiment_dissatisfied_rounded, size: 64, color: p.textMuted),
                const SizedBox(height: 16),
                Text('No records match your query', style: TextStyle(color: p.textSecondary)),
              ],
            ),
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: context.r.pageInsets,
          itemCount: results.length,
          itemBuilder: (context, index) {
            final result = results[index];
            return _buildResultTile(result);
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          'Search error: $e',
          style: TextStyle(color: p.redFg),
        ),
      ),
    );
  }

  Widget _buildResultTile(SearchResult result) {
    final p = context.palette;
    IconData leadingIcon;
    Color iconColor;
    String route = '';

    switch (result.resultType.toLowerCase()) {
      case 'student':
        leadingIcon = Icons.person_rounded;
        iconColor = p.iosBlue;
        route = '/students/${result.resultId}';
        break;
      case 'event':
        leadingIcon = Icons.event_rounded;
        iconColor = p.greenFg;
        route = '/events/${result.resultId}';
        break;
      case 'team':
        leadingIcon = Icons.groups_rounded;
        iconColor = p.amberFg;
        route = '/registration';
        break;
      case 'member':
        leadingIcon = Icons.shield_rounded;
        iconColor = p.iosBlue;
        route = '/profile';
        break;
      default:
        leadingIcon = Icons.search_rounded;
        iconColor = p.textSecondary;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ClayCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          onTap: () {
            if (route.isNotEmpty) {
              // Trigger refresh of search history log
              ref.invalidate(searchHistoryProvider);
              context.push(route);
            }
          },
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(leadingIcon, color: iconColor),
          ),
          title: Text(
            result.primaryText,
            style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            result.secondaryText,
            style: TextStyle(color: p.textSecondary, fontSize: 12),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Category Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.subtle,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  result.resultType.toUpperCase(),
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
