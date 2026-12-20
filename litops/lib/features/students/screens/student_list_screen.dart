import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/responsive.dart';
import '../providers/student_providers.dart';
import '../../admin/providers/admin_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/models/models.dart';

class StudentListScreen extends ConsumerStatefulWidget {
  const StudentListScreen({super.key});

  @override
  ConsumerState<StudentListScreen> createState() => _StudentListScreenState();
}

class _StudentListScreenState extends ConsumerState<StudentListScreen> {
  final _searchCtrl = TextEditingController();
  bool _isFilterExpanded = false;

  final List<String> _departments = [
    'All',
    'CSE',
    'ISE',
    'CI',
    'CB',
    'RI',
    'ECE',
    'VL',
    'EI',
    'EE',
    'CV',
    'ME'
  ];

  final List<String> _years = ['All', '1', '2', '3', '4'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    ref.read(studentFilterProvider.notifier).reset();
  }

  int _getActiveFilterCount(StudentFilterState filters) {
    int count = 0;
    if (filters.academicYear != 'All') count++;
    if (filters.department != 'All') count++;
    if (filters.year != 'All') count++;
    if (filters.section != 'All') count++;
    if (filters.searchQuery.isNotEmpty) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(studentFilterProvider);
    final paginatedAsync = ref.watch(paginatedStudentsProvider);
    final academicYearsAsync = ref.watch(distinctAcademicYearsProvider);
    final sectionsAsync = ref.watch(distinctSectionsProvider);
    final activeArchiveAsync = ref.watch(activeYearlyArchiveProvider);

    final r = Responsive(context);
    final activeArchive = activeArchiveAsync.value;
    final currentFestYear = activeArchive?.festYear ?? 2026;
    final currentAcadYear =
        '${currentFestYear - 1}-${currentFestYear.toString().substring(2)}';

    final roleConfig = ref.watch(roleConfigProvider);
    final bool isSuperAdmin = roleConfig.isSuperAdmin;

    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Student Database',
        showBack: true,
        actions: [
          CircleIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh Database',
            onTap: () {
              ref.invalidate(studentMasterListProvider);
              ref.invalidate(registrationsListProvider);
              ref.invalidate(distinctAcademicYearsProvider);
              ref.invalidate(distinctSectionsProvider);
            },
          ),
          SizedBox(width: 6),
          IosMoreButton(
            tooltip: 'Student Database Actions',
            quickSegmentsBuilder: (menuCtx) => [
              IosMenuQuickSegment(
                icon: _isFilterExpanded
                    ? Icons.filter_list_off_rounded
                    : Icons.filter_list_rounded,
                tooltip: 'Filter',
                onTap: () =>
                    setState(() => _isFilterExpanded = !_isFilterExpanded),
              ),
              IosMenuQuickSegment(
                icon: Icons.refresh_rounded,
                tooltip: 'Sync',
                onTap: () {
                  ref.invalidate(studentMasterListProvider);
                  ref.invalidate(registrationsListProvider);
                  ref.invalidate(distinctAcademicYearsProvider);
                  ref.invalidate(distinctSectionsProvider);
                },
              ),
              if (isSuperAdmin)
                IosMenuQuickSegment(
                  icon: Icons.storage_rounded,
                  tooltip: 'Manage',
                  onTap: () => context.push('/students/manage'),
                ),
            ],
            actionsBuilder: (menuCtx) => [
              IosMenuAction(
                label: _isFilterExpanded ? 'Hide Filters' : 'Filter Students',
                subtitle: 'Branch, year, section & status',
                icon: Icons.tune_rounded,
                onTap: () =>
                    setState(() => _isFilterExpanded = !_isFilterExpanded),
              ),
              if (isSuperAdmin)
                IosMenuAction(
                  label: 'Database Management',
                  subtitle: 'Bulk import & archive controls',
                  icon: Icons.storage_rounded,
                  hasChevron: true,
                  onTap: () => context.push('/students/manage'),
                ),
              IosMenuAction(
                label: 'Clear Active Filters',
                icon: Icons.clear_all_rounded,
                onTap: () {
                  _searchCtrl.clear();
                  ref.read(studentFilterProvider.notifier).reset();
                },
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar & Filter Toggle Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (val) {
                      ref
                          .read(studentFilterProvider.notifier)
                          .setSearchQuery(val.trim());
                    },
                    style: GoogleFonts.inter(
                        color: p.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Search by USN or Name...',
                      hintStyle: GoogleFonts.inter(color: p.textMuted),
                      prefixIcon:
                          Icon(Icons.search, color: p.textMuted),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear,
                                  color: p.textMuted),
                              onPressed: () {
                                _searchCtrl.clear();
                                ref
                                    .read(studentFilterProvider.notifier)
                                    .setSearchQuery('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: p.card,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                            color: p.borderSoft, width: 1),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                            color: p.borderSoft, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                            color: p.iosBlue, width: 1.4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildFilterToggleButton(filters),
              ],
            ),
          ),

          // Expandable Filter Panel
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildFilterPanel(r, filters,
                academicYearsAsync.value ?? [], sectionsAsync.value ?? []),
            crossFadeState: _isFilterExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
          ),

          // Filter Summary Header
          _buildResultsSummaryBanner(filters),

          // Main Student List Render (Server-Side Paginated)
          Expanded(
            child: paginatedAsync.when(
              data: (result) {
                if (result.students.isEmpty) {
                  return EmptyView(
                    icon: Icons.person_off_outlined,
                    title: 'No student records found.',
                    subtitle:
                        'Adjust your search query or clear filters to locate records.',
                  );
                }

                final studentIds = result.students.map((s) => s.id).toList();
                final registrationsAsync =
                    ref.watch(pageRegistrationsProvider(studentIds));

                return Stack(
                  children: [
                    RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(studentMasterListProvider);
                        ref.invalidate(registrationsListProvider);
                      },
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                        cacheExtent: 800,
                        padding: EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 1,
                          bottom: r.bottomSpacing(extra: 100),
                        ),
                        itemCount: result.students.length,
                        itemBuilder: (context, index) {
                          final student = result.students[index];
                          final isRegistered =
                              registrationsAsync.value?.contains(student.id) ??
                                  false;
                          final isHistorical = student.academicYear != null &&
                              student.academicYear != currentAcadYear;

                          return RepaintBoundary(
                            child: _buildStudentCard(student, isRegistered,
                                isHistorical, isSuperAdmin, r),
                          );
                        },
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: r.bottomSpacing(
                          extra:
                              -90), // Floating exactly above the bottom navbar
                      child: _buildPaginationFooter(filters, result.totalCount),
                    ),
                  ],
                );
              },
              loading: () =>
                  const LoadingView(message: 'Loading student records...'),
              error: (err, _) => ErrorView(
                message: 'Error loading students: $err',
                onRetry: () {
                  ref.invalidate(paginatedStudentsProvider);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToggleButton(StudentFilterState filters) {
    final activeFilters = _getActiveFilterCount(filters);
    return Material(
      color: Colors.transparent,
      child: InkWell(
      onTap: () {
        setState(() {
          _isFilterExpanded = !_isFilterExpanded;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _isFilterExpanded
              ? context.palette.blueBg
              : context.palette.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isFilterExpanded
                ? context.palette.iosBlue
                : context.palette.borderSoft,
            width: 1,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isFilterExpanded ? Icons.filter_list_off : Icons.filter_list,
                  color: _isFilterExpanded
                      ? context.palette.iosBlue
                      : context.palette.textPrimary,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  'Filters',
                  style: GoogleFonts.inter(
                    color: _isFilterExpanded
                        ? context.palette.iosBlue
                        : context.palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            if (activeFilters > 0)
              Positioned(
                top: -8,
                right: -10,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.palette.iosBlue,
                    shape: BoxShape.circle,
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    activeFilters.toString(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildFilterPanel(
    Responsive r,
    StudentFilterState filters,
    List<String> academicYears,
    List<String> sections,
  ) {
    final p = context.palette;
    final List<String> dropdownAcademicYears = ['All'] + academicYears;
    final List<String> dropdownSections = ['All'] + sections;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.borderSoft, width: 1),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Filter Database',
                style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              TextButton(
                onPressed: _resetFilters,
                child: Text('Reset All',
                    style: TextStyle(color: p.redFg, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dropdowns Grid
          Row(
            children: [
              // Academic Year
              Expanded(
                child: _buildFilterDropdown(
                  label: 'Academic Year',
                  value: filters.academicYear,
                  items: dropdownAcademicYears,
                  onChanged: (v) {
                    if (v != null) {
                      ref
                          .read(studentFilterProvider.notifier)
                          .setAcademicYear(v);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              // Department
              Expanded(
                child: _buildFilterDropdown(
                  label: 'Department/Branch',
                  value: filters.department,
                  items: _departments,
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(studentFilterProvider.notifier).setDepartment(v);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              // Student Year
              Expanded(
                child: _buildFilterDropdown(
                  label: 'Student Year',
                  value: filters.year,
                  items: _years,
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(studentFilterProvider.notifier).setYear(v);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              // Section
              Expanded(
                child: _buildFilterDropdown(
                  label: 'Section',
                  value: filters.section,
                  items: dropdownSections,
                  onChanged: (v) {
                    if (v != null) {
                      ref.read(studentFilterProvider.notifier).setSection(v);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: p.textMuted,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: items.contains(value) ? value : items.first,
          onChanged: onChanged,
          isExpanded: true,
          style: GoogleFonts.inter(
              color: p.textPrimary, fontSize: 13),
          dropdownColor: p.card,
          decoration: InputDecoration(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            filled: true,
            fillColor: p.subtle,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: p.borderSoft),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: p.borderSoft),
            ),
          ),
          items: items.map((i) {
            return DropdownMenuItem(
              value: i,
              child: Text(i == 'All' ? 'All $label' : i),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildResultsSummaryBanner(StudentFilterState filters) {
    final p = context.palette;
    final List<String> activeLabels = [];
    if (filters.academicYear != 'All') activeLabels.add(filters.academicYear);
    if (filters.department != 'All') activeLabels.add(filters.department);
    if (filters.year != 'All') activeLabels.add('Year ${filters.year}');
    if (filters.section != 'All') {
      activeLabels.add('Section ${filters.section}');
    }
    if (filters.searchQuery.isNotEmpty) {
      activeLabels.add('Search: "${filters.searchQuery}"');
    }

    final showingText = activeLabels.join('  •  ');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: p.strip,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.borderSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Student Database Cohort',
                style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              if (_getActiveFilterCount(filters) > 0)
                TextButton(
                  onPressed: _resetFilters,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Clear Filters',
                    style: TextStyle(
                        color: p.redFg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          if (showingText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              showingText,
              style: GoogleFonts.inter(
                color: p.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStudentCard(Student s, bool isRegistered, bool isHistorical,
      bool isSuperAdmin, Responsive r) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.borderSoft, width: 1),
        boxShadow: p.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: () => context.push('/students/${s.id}'),
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: p.blueBg,
                  child: Text(
                    s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                    style: GoogleFonts.inter(
                      color: p.blueFg,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              s.name,
                              style: GoogleFonts.inter(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _buildSourceBadge(isHistorical),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.usn} • ${s.branch} • Year ${s.year}',
                        style: GoogleFonts.inter(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Academic Year: ${s.academicYear ?? 'N/A'} • Sec ${s.section ?? 'N/A'}',
                        style: GoogleFonts.inter(
                          color: p.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildStatusChip(isRegistered),
                          Row(
                            children: [
                              if (s.phone != null && s.phone!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: Icon(Icons.phone_outlined,
                                      size: 14, color: p.textMuted),
                                ),
                              if (s.email != null && s.email!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8.0),
                                  child: Icon(Icons.mail_outline,
                                      size: 14, color: p.textMuted),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right,
                    color: p.textMuted, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(bool isReg) {
    final p = context.palette;
    final fg = isReg ? p.greenFg : p.redFg;
    final bg = isReg ? p.greenBg : p.redBg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: fg.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: fg,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isReg ? 'Registered' : 'Not Registered',
            style: GoogleFonts.inter(
              color: fg,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceBadge(bool isHistorical) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: !isHistorical ? p.blueBg : p.subtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: !isHistorical
              ? p.iosBlue.withValues(alpha: 0.25)
              : p.borderSoft,
        ),
      ),
      child: Text(
        !isHistorical ? 'Current' : 'Historical',
        style: GoogleFonts.inter(
          color: !isHistorical ? p.blueFg : p.textMuted,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildPaginationFooter(StudentFilterState filters, int totalCount) {
    final p = context.palette;
    final fromIndex = (filters.page - 1) * filters.pageSize + 1;
    final toIndex = (fromIndex + filters.pageSize - 1) > totalCount
        ? totalCount
        : (fromIndex + filters.pageSize - 1);

    final bool hasPrevious = filters.page > 1;
    final bool hasNext = toIndex < totalCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: p.borderSoft,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            totalCount == 0
                ? 'Showing 0 students'
                : 'Showing $fromIndex-$toIndex of $totalCount',
            style: GoogleFonts.inter(
                color: p.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                onPressed: hasPrevious
                    ? () => ref
                        .read(studentFilterProvider.notifier)
                        .setPage(filters.page - 1)
                    : null,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                      color: hasPrevious
                          ? p.iosBlue
                          : p.borderSoft),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: Text('Prev',
                    style: TextStyle(
                        color: hasPrevious
                            ? p.iosBlue
                            : p.textMuted,
                        fontSize: 11)),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: hasNext
                    ? () => ref
                        .read(studentFilterProvider.notifier)
                        .setPage(filters.page + 1)
                    : null,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                      color: hasNext
                          ? p.iosBlue
                          : p.borderSoft),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: Text('Next',
                    style: TextStyle(
                        color: hasNext
                            ? p.iosBlue
                            : p.textMuted,
                        fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
