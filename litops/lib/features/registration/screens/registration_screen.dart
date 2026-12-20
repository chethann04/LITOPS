import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../events/screens/event_detail_screen.dart';
import '../../events/screens/events_screen.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../../attendance/screens/attendance_screen.dart';
import '../../../core/utils/app_utils.dart';

final activeEventsProvider = StreamProvider<List<Event>>((ref) async* {
  Future<List<Event>> fetchEvents() async {
    try {
      List<dynamic> data = [];
      try {
        data = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select()
            .inFilter('status', [
              'registration_open',
              'ongoing',
              'Registration Open',
              'Ongoing',
              'registration-open',
            ]);
      } catch (queryErr) {
        debugPrint('⚠️ [Registration] inFilter error: $queryErr');
      }

      if (data.isEmpty) {
        // Resilient fallback: fetch all events and filter in Dart so no formatting/casing mismatch fails
        final allData = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select();
        data = (allData as List).where((row) {
          final s = (row['status'] as String? ?? '').toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
          return s == 'registration_open' || s == 'ongoing';
        }).toList();
      }

      final list = data.map((e) => Event.fromJson(e)).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    } catch (e) {
      debugPrint('Error fetching active registration events: $e');
      return [];
    }
  }

  yield await fetchEvents();
  await for (final _ in Stream.periodic(const Duration(seconds: 4))) {
    yield await fetchEvents();
  }
});

const _branchDisplayNames = {
  'CSE': 'Computer Science',
  'ISE': 'Information Science',
  'CI': 'Artificial Intelligence and Machine Learning',
  'CB': 'Computer Science and Business Studies',
  'RI': 'Robotics & Intelligence',
  'ECE': 'Electronics & Communication',
  'VL': 'VLSI',
  'EI': 'Electronics & Instrumentation',
  'EE': 'Electrical & Electronics',
  'CV': 'Civil',
  'ME': 'Mechanical',
};

class RegistrationScreen extends ConsumerStatefulWidget {
  final Event? initialEvent;
  const RegistrationScreen({super.key, this.initialEvent});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> with SingleTickerProviderStateMixin {
  // Step 1 state
  Event? _selectedEvent;
  List<Event> _events = [];
  bool _loadingEvents = true;
  
  // Team name = first participant's department
  String? _teamDepartment;
  
  // Participants list
  List<Student?> _participants = [];
  
  // Active slot for adding participants
  int _activeSlotIndex = 0;
  
  // Search/autocomplete variables
  final _searchController = TextEditingController();
  List<Student> _searchSuggestions = [];
  Timer? _debounceTimer;
  final bool _searching = false;
  
  // UI state
  int _currentStep = 0; // 0: select event, 1: add participants, 2: review & submit
  int _registrationMode = 0; // 0: barcode, 1: manual
  
  // Form state (for manual entry if student not found)
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  String _branch = 'CSE';
  int _year = 1;
  Student? _selectedStudentFromSearch;
  
  // Submission state
  bool _submitting = false;
  bool _scanEnabled = true;
  
  final List<String> _branches = [
    'CSE', 'ISE', 'CI', 'CB', 'RI', 'ECE', 'VL', 'EI', 'EE', 'CV', 'ME'
  ];

  @override
  void initState() {
    super.initState();
    _loadEvents();
    _searchController.addListener(_onSearchUsnChanged);
  }

  /// Pre-fills branch and year dropdowns based on the USN typed in the search field.\r
  /// This is a UI CONVENIENCE ONLY — it never overwrites the stored USN.\r
  /// The admission year embedded in the USN (e.g., '22' in 4MC22CS001) is NEVER modified.\r
  void _onSearchUsnChanged() {
    final usn = _searchController.text.trim().toUpperCase();
    final inferredBranch = AppUtils.extractBranchFromUsn(usn);
    final inferredYear = AppUtils.inferCurrentStudyYearFromUsn(usn);
    
    setState(() {
      if (_branches.contains(inferredBranch)) {
        _branch = inferredBranch;
      }
      if (inferredYear != null) {
        _year = inferredYear;
      }
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchUsnChanged);
    _searchController.dispose();
    _debounceTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    try {
      List<dynamic> data = [];
      try {
        data = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select()
            .inFilter('status', [
              'registration_open',
              'ongoing',
              'Registration Open',
              'Ongoing',
              'registration-open',
            ]);
      } catch (e) {
        debugPrint('⚠️ [Registration] inFilter error: $e');
      }

      if (data.isEmpty) {
        // Fallback: fetch all events and filter in memory
        final allData = await SupabaseConfig.client
            .from(SupabaseTables.events)
            .select();
        data = (allData as List).where((row) {
          final s = (row['status'] as String? ?? '').toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
          return s == 'registration_open' || s == 'ongoing';
        }).toList();
      }

      if (mounted) {
        final eventsList = data.map((e) => Event.fromJson(e)).toList();
        // Sort in Dart by name safely
        eventsList.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

        // If an initialEvent was passed, ensure it is available in the list
        if (widget.initialEvent != null) {
          final exists = eventsList.any((e) => e.id == widget.initialEvent!.id);
          if (!exists) {
            eventsList.add(widget.initialEvent!);
            eventsList.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
          }
        }

        setState(() {
          _events = eventsList;
          if (widget.initialEvent != null) {
            final match = _events.where((e) => e.id == widget.initialEvent!.id).firstOrNull ?? widget.initialEvent!;
            _selectedEvent = match;
            if (match.status == EventStatus.registrationOpen) {
              _initializeSlots();
              _currentStep = 1;
            } else {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  AppToast.warning(
                    context,
                    'Registration is closed for "${match.name}". No registrations can be taken.',
                    title: 'Registration Closed',
                  );
                }
              });
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading events: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingEvents = false);
      }
    }
  }

  void _initializeSlots() {
    if (_selectedEvent == null) return;
    int size = _selectedEvent!.isTeamEvent ? _selectedEvent!.teamSize : 1;
    _participants = List.filled(size, null);
    _teamDepartment = null;
    _activeSlotIndex = 0;
    _clearSearchAndForm();
  }

  void _clearSearchAndForm() {
    _searchController.clear();
    _nameController.clear();
    _phoneController.clear();
    _emailController.clear();
    setState(() {
      _searchSuggestions = [];
      _selectedStudentFromSearch = null;
      _branch = 'CSE';
      _year = 1;
      _scanEnabled = true;
    });
  }

  Future<void> _searchStudents(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchSuggestions = [];
      });
      return;
    }

    final searchQuery = query.trim().toUpperCase();

    try {
      // First search in student_master
      final studentData = await SupabaseConfig.client
          .from(SupabaseTables.studentMaster)
          .select()
          .ilike('usn', '%$searchQuery%')
          .limit(10);

      List<Student> students = (studentData as List).map((s) => Student.fromJson(s)).toList();

      // Then search in profiles
      if (students.length < 10) {
        final profileData = await SupabaseConfig.client
            .from(SupabaseTables.profiles)
            .select()
            .ilike('usn', '%$searchQuery%')
            .limit(10 - students.length);

        for (var p in profileData) {
          final profile = Profile.fromJson(p);
          final exists = students.any((s) => s.usn == profile.usn);
          if (!exists && profile.usn != null) {
            students.add(
              Student(
                id: '-1',
                usn: profile.usn!,
                name: profile.fullName,
                branch: profile.branch ?? 'CS',
                year: profile.year ?? 1,
                phone: profile.phone,
                email: profile.email,
                status: StudentStatus.active,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              ),
            );
          }
        }
      }

      setState(() {
        _searchSuggestions = students;
      });
    } catch (e) {
      debugPrint('Search error: $e');
      setState(() {
        _searchSuggestions = [];
      });
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _searchStudents(query);
    });
  }

  Future<void> _selectStudentFromSearch(Student student) async {
    final inferredBranch = AppUtils.extractBranchFromUsn(student.usn);

    setState(() {
      _selectedStudentFromSearch = student;
      _searchController.text = student.usn;
      _searchSuggestions = [];
      _nameController.text = student.name;
      _phoneController.text = student.phone ?? '';
      _emailController.text = student.email ?? '';
      if (_branches.contains(inferredBranch)) {
        _branch = inferredBranch;
      } else {
        final stdBranch = AppUtils.mapUsnBranchToOfficial(student.branch);
        _branch = _branches.contains(stdBranch) ? stdBranch : _branches.first;
      }
      // Use the DB-stored year for existing students, not the dynamically inferred one.
      // The inferred year is only an estimate and must not overwrite CSV-imported values.
      _year = student.year;
    });
  }

  Future<void> _confirmParticipant() async {
    if (_selectedEvent == null) return;

    if (_selectedEvent!.status != EventStatus.registrationOpen) {
      if (mounted) {
        AppToast.warning(
          context,
          'Registration is closed for "${_selectedEvent!.name}". No new registrations will be accepted.',
          title: 'Registration Closed',
        );
      }
      return;
    }

    // Check branch participation constraint
    final constraintsSummary = ref.read(eventConstraintsSummaryProvider(_selectedEvent!.id)).value ?? [];
    final constraint = constraintsSummary.firstWhere(
      (c) => c['branch'] == _branch,
      orElse: () => {},
    );
    if (constraint.isNotEmpty) {
      final int maxParticipants = constraint['max'] as int;
      final int currentParticipants = constraint['current'] as int;
      
      // Count how many of this branch are already in the _participants list
      final int pendingCount = _participants.where((p) => p != null && p.branch == _branch && (_selectedStudentFromSearch == null || p.id != _selectedStudentFromSearch!.id)).length;
      
      if (currentParticipants + pendingCount + 1 > maxParticipants) {
        if (mounted) {
          AppToast.failed(
            context,
            'Limit exceeded! Only $maxParticipants participants from $_branch are allowed for this event.',
            title: 'Limit Exceeded',
          );
        }
        return;
      }
    }

    // For team events, check department matching
    if (_selectedEvent!.isTeamEvent && _teamDepartment != null) {
      if (_branch != _teamDepartment) {
        if (mounted) {
          AppToast.warning(
            context,
            'This team already belongs to ${_branchDisplayNames[_teamDepartment]}. Only ${_branchDisplayNames[_teamDepartment]} students can be added.',
            title: 'Team Department Mismatch',
          );
        }
        return;
      }
    }

    Student? student;

    if (_selectedStudentFromSearch != null) {
      final modifiedStudent = _selectedStudentFromSearch!.copyWith(
        branch: _branch,
        year: _year,
      );
      // If we have a real student from DB
      if (modifiedStudent.id != '-1') {
        student = modifiedStudent;
        try {
          await SupabaseConfig.client
              .from(SupabaseTables.studentMaster)
              .update({
                'branch': _branch,
                'year': _year,
              })
              .eq('id', student.id);
        } catch (e) {
          debugPrint('Error updating student master in DB: $e');
        }
      } else {
        // It's a profile student, we need to upsert to student_master
        student = await _upsertStudentFromProfile(modifiedStudent);
      }
    } else {
      // Manual entry, must validate and upsert
      if (!_formKey.currentState!.validate()) return;
      student = await _upsertStudentManual();
    }

    if (student == null) return;

    // Check if already in participants
    if (_participants.any((p) => p?.id == student!.id)) {
      if (mounted) {
        AppToast.warning(
          context,
          '${student.name} is already added!',
          title: 'Already Added',
        );
      }
      return;
    }

    setState(() {
      _participants[_activeSlotIndex] = student;
      
      // Set team department on first participant
      if (_selectedEvent!.isTeamEvent && _activeSlotIndex == 0) {
        _teamDepartment = student!.branch;
      }

      // Move to next empty slot
      for (int i = 0; i < _participants.length; i++) {
        if (_participants[i] == null) {
          _activeSlotIndex = i;
          break;
        }
      }
      
      _clearSearchAndForm();
    });
  }

  Future<Student?> _upsertStudentFromProfile(Student tempStudent) async {
    try {
      final studentData = {
        'usn': tempStudent.usn,
        'name': tempStudent.name,
        'branch': tempStudent.branch,
        'year': tempStudent.year,
        'phone': tempStudent.phone,
        'email': tempStudent.email,
        'status': 'active',
      };

      final existing = await SupabaseConfig.client
          .from(SupabaseTables.studentMaster)
          .select()
          .ilike('usn', tempStudent.usn)
          .maybeSingle();

      if (existing != null) {
        final updated = await SupabaseConfig.client
            .from(SupabaseTables.studentMaster)
            .update(studentData)
            .eq('id', existing['id'])
            .select()
            .single();
        return Student.fromJson(updated);
      } else {
        final inserted = await SupabaseConfig.client
            .from(SupabaseTables.studentMaster)
            .insert(studentData)
            .select()
            .single();
        return Student.fromJson(inserted);
      }
    } catch (e) {
      debugPrint('Upsert error: $e');
      return null;
    }
  }

  Future<Student?> _upsertStudentManual() async {
    final name = _nameController.text.trim();
    final usn = _searchController.text.trim().toUpperCase();
    
    if (name.isEmpty || usn.isEmpty) return null;

    try {
      final studentData = {
        'usn': usn,
        'name': name,
        'branch': _branch,
        'year': _year,
        'phone': _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        'email': _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
        'status': 'active',
      };

      final existing = await SupabaseConfig.client
          .from(SupabaseTables.studentMaster)
          .select()
          .ilike('usn', usn)
          .maybeSingle();

      if (existing != null) {
        final updated = await SupabaseConfig.client
            .from(SupabaseTables.studentMaster)
            .update(studentData)
            .eq('id', existing['id'])
            .select()
            .single();
        return Student.fromJson(updated);
      } else {
        final inserted = await SupabaseConfig.client
            .from(SupabaseTables.studentMaster)
            .insert(studentData)
            .select()
            .single();
        return Student.fromJson(inserted);
      }
    } catch (e) {
      debugPrint('Upsert error: $e');
      return null;
    }
  }

  void _removeParticipant(int index) {
    setState(() {
      _participants[index] = null;
      // Reset team department if removing first participant
      if (_selectedEvent!.isTeamEvent && index == 0) {
        _teamDepartment = null;
      }
      _activeSlotIndex = index;
    });
  }

  void _editStudentBranchAndYear(int index) {
    final student = _participants[index];
    if (student == null) return;

    final inferredBranch = AppUtils.extractBranchFromUsn(student.usn);
    String selectedBranch;
    if (_branches.contains(inferredBranch)) {
      selectedBranch = inferredBranch;
    } else {
      final stdBranch = AppUtils.mapUsnBranchToOfficial(student.branch);
      selectedBranch = _branches.contains(stdBranch) ? stdBranch : _branches.first;
    }
    // Use the DB-stored year, not the dynamically inferred one.
    int selectedYear = student.year;

    showDialog(
      context: context,
      builder: (context) {
        final p = context.palette;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: p.borderSoft)),
              title: Text(
                'Edit Details for ${student.name}',
                style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: selectedBranch,
                    dropdownColor: p.card,
                    decoration: InputDecoration(
                      labelText: 'Branch',
                      labelStyle: TextStyle(color: p.textSecondary),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.borderSoft)),
                    ),
                    items: _branches
                        .map((b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                _branchDisplayNames[b] ?? b,
                                style: TextStyle(color: p.textPrimary),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => selectedBranch = v);
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: selectedYear,
                    dropdownColor: p.card,
                    decoration: InputDecoration(
                      labelText: 'Year',
                      labelStyle: TextStyle(color: p.textSecondary),
                      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.borderSoft)),
                    ),
                    items: [1, 2, 3, 4]
                        .map((y) => DropdownMenuItem(
                              value: y,
                              child: Text(
                                '$y Year',
                                style: TextStyle(color: p.textPrimary),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => selectedYear = v);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final updatedStudent = student.copyWith(
                      branch: selectedBranch,
                      year: selectedYear,
                    );
                    
                    setState(() {
                      _participants[index] = updatedStudent;
                    });
                    
                    Navigator.pop(context);

                    try {
                      await SupabaseConfig.client
                          .from(SupabaseTables.studentMaster)
                          .update({
                            'branch': selectedBranch,
                            'year': selectedYear,
                          })
                          .eq('id', student.id);
                    } catch (e) {
                      debugPrint('Error updating student details in DB: $e');
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LitColors.moss,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _submitRegistration() async {
    if (_selectedEvent == null) return;
    
    if (_selectedEvent!.status != EventStatus.registrationOpen) {
      if (mounted) {
        AppToast.warning(
          context,
          'Registration is closed for "${_selectedEvent!.name}". No new registrations will be accepted.',
          title: 'Registration Closed',
        );
      }
      return;
    }

    // Safety check live database status
    try {
      final liveStatusRes = await SupabaseConfig.client
          .from(SupabaseTables.events)
          .select('status')
          .eq('id', _selectedEvent!.id)
          .maybeSingle();
      if (liveStatusRes != null && liveStatusRes['status'] != EventStatus.registrationOpen.value) {
        if (mounted) {
          AppToast.warning(
            context,
            'Registration was just closed for "${_selectedEvent!.name}". No registrations can be taken.',
            title: 'Registration Closed',
          );
        }
        return;
      }
    } catch (_) {}

    // Final safety check for branch participation constraints
    final constraintsSummary = ref.read(eventConstraintsSummaryProvider(_selectedEvent!.id)).value ?? [];
    for (final c in constraintsSummary) {
      final branch = c['branch'] as String;
      final maxVal = c['max'] as int;
      final current = c['current'] as int;
      
      final toRegisterCount = _participants.where((p) => p != null && p.branch == branch).length;
      if (current + toRegisterCount > maxVal) {
        if (mounted) {
          AppToast.failed(
            context,
            'Branch limit reached: $branch has reached the maximum of $maxVal participants for this event.',
            title: 'Branch Limit Reached',
          );
        }
        return;
      }
    }

    setState(() => _submitting = true);

    try {
      final profile = ref.read(currentProfileProvider);
      final userId = profile!.id;
      final method = _registrationMode == 0 ? 'barcode' : 'manual';

      if (!_selectedEvent!.isTeamEvent) {
        final student = _participants[0]!;

        // Check duplicates
        final duplicate = await SupabaseConfig.client
            .from(SupabaseTables.registrations)
            .select('id')
            .eq('event_id', _selectedEvent!.id)
            .eq('student_id', student.id)
            .eq('is_cancelled', false)
            .maybeSingle();

        if (duplicate != null) {
          if (mounted) {
            AppToast.warning(
              context,
              'Student already registered for this event!',
              title: 'Already Registered',
            );
          }
          setState(() => _submitting = false);
          return;
        }

        // Insert registration
        final regData = await SupabaseConfig.client
            .from(SupabaseTables.registrations)
            .insert({
              'event_id': _selectedEvent!.id,
              'student_id': student.id,
              'registration_method': method,
              'registered_by': userId,
            })
            .select()
            .single();

        // Auto mark attendance
        final existingAttendance = await SupabaseConfig.client
            .from(SupabaseTables.attendance)
            .select('id')
            .eq('event_id', _selectedEvent!.id)
            .eq('registration_id', regData['id'])
            .maybeSingle();

        if (existingAttendance == null) {
          await SupabaseConfig.client.from(SupabaseTables.attendance).insert({
            'event_id': _selectedEvent!.id,
            'registration_id': regData['id'],
            'student_id': student.id,
            'marked_by': userId,
          });
        }

        if (mounted) {
          showTopNotification(
            context,
            'Successfully registered ${student.name} for ${_selectedEvent!.name}!',
            type: NotificationType.success,
          );
        }
      } else {
        final teamName = _branchDisplayNames[_teamDepartment] ?? _teamDepartment!;
        final captain = _participants[0]!;

        final teamData = await SupabaseConfig.client
            .from(SupabaseTables.teams)
            .insert({
              'event_id': _selectedEvent!.id,
              'team_name': teamName,
              'captain_id': captain.id,
              'registered_by': userId,
            })
            .select()
            .single();

        final teamId = teamData['id'];

        for (int i = 0; i < _participants.length; i++) {
          final student = _participants[i]!;
          final isCaptain = (i == 0);

          final existingTeamMember = await SupabaseConfig.client
              .from(SupabaseTables.teamMembers)
              .select('id')
              .eq('team_id', teamId)
              .eq('student_id', student.id)
              .maybeSingle();

          if (existingTeamMember == null) {
            await SupabaseConfig.client.from(SupabaseTables.teamMembers).insert({
              'team_id': teamId,
              'student_id': student.id,
              'is_captain': isCaptain,
            });
          }

          final duplicate = await SupabaseConfig.client
              .from(SupabaseTables.registrations)
              .select('id')
              .eq('event_id', _selectedEvent!.id)
              .eq('student_id', student.id)
              .eq('is_cancelled', false)
              .maybeSingle();

          String regId;
          if (duplicate == null) {
            final regData = await SupabaseConfig.client.from(SupabaseTables.registrations).insert({
              'event_id': _selectedEvent!.id,
              'student_id': student.id,
              'team_id': teamId,
              'registration_method': method,
              'registered_by': userId,
            }).select().single();
            regId = regData['id'];
          } else {
            regId = duplicate['id'];
          }

          final existingAttendance = await SupabaseConfig.client
              .from(SupabaseTables.attendance)
              .select('id')
              .eq('event_id', _selectedEvent!.id)
              .eq('registration_id', regId)
              .maybeSingle();

          if (existingAttendance == null) {
            await SupabaseConfig.client.from(SupabaseTables.attendance).insert({
              'event_id': _selectedEvent!.id,
              'registration_id': regId,
              'student_id': student.id,
              'marked_by': userId,
            });
          }
        }

        if (mounted) {
          showTopNotification(
            context,
            'Successfully registered team "$teamName" for ${_selectedEvent!.name}!',
            type: NotificationType.success,
          );
        }
      }

      ref.invalidate(eventRegistrationsCountProvider(_selectedEvent!.id));
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(eventConstraintsSummaryProvider(_selectedEvent!.id));
      ref.invalidate(eventsListProvider);
      ref.invalidate(eventAttendanceProvider(_selectedEvent!.id));
      ref.invalidate(activeEventsProvider);
      
      // Reset to step 0
      setState(() {
        _currentStep = 0;
        _initializeSlots();
      });
    } catch (e) {
      if (mounted) {
        AppToast.failed(
          context,
          'Registration error: $e',
          title: 'Registration Error',
        );
      }
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserRoleProvider);
    final profile = ref.watch(currentProfileProvider);
    
    final year = profile?.year;
    final isAllowed = role.canRegisterParticipants || role.canManualEntry || (year != null && year >= 1 && year <= 4);
    
    final p = context.palette;
    if (!isAllowed) {
      return Scaffold(
        backgroundColor: p.canvas,
        appBar: LitLifeAppBar(
          title: 'Registration Center',
          showBack: true,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: CircleIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/dashboard');
                  }
                },
              ),
            ),
          ),
        ),
        body: const EmptyView(
          icon: Icons.lock_outline,
          title: 'Access Restricted',
          subtitle: 'You do not have permissions to register participants.',
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Registration Center',
        showBack: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: CircleIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onTap: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/dashboard');
                }
              },
            ),
          ),
        ),
      ),
      body: _loadingEvents
          ? const LoadingView(message: 'Loading active events...')
          : _events.isEmpty
              ? const EmptyView(
                  icon: Icons.event_busy_rounded,
                  title: 'No Active Events',
                  subtitle: 'There are no ongoing or registration-open events.',
                )
              : _currentStep == 0
                  ? _buildStepSelectEvent()
                  : _currentStep == 1
                      ? _buildStepAddParticipants()
                      : _buildStepReview(),
    );
  }

  Widget _buildStepSelectEvent() {
    final p = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Step 1: Select Event',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose an ongoing event to register for',
            style: GoogleFonts.inter(
              color: p.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 20),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _events.length,
            itemBuilder: (context, index) {
              final event = _events[index];
              final isSelected = _selectedEvent?.id == event.id;
              final categoryColor = AppTheme.getCategoryColor(event.category.value);
              
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GestureDetector(
                  onTap: () {
                    if (event.status != EventStatus.registrationOpen) {
                      AppToast.warning(
                        context,
                        'Registration is closed for "${event.name}". No new registrations will be accepted.',
                        title: 'Registration Closed',
                      );
                      return;
                    }
                    setState(() {
                      _selectedEvent = event;
                      _initializeSlots();
                      _currentStep = 1;
                    });
                  },
                  child: ClayCard(
                    borderColor: isSelected ? categoryColor : null,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: categoryColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                event.category.label,
                                style: GoogleFonts.inter(
                                  color: categoryColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            const Spacer(),
                            StatusChip(label: event.status.label),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          event.name,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: event.isTeamEvent 
                                    ? p.blueBg
                                    : p.greenBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                event.isTeamEvent 
                                    ? 'Team Event (${event.teamSize})'
                                    : 'Individual Event',
                                style: GoogleFonts.inter(
                                  color: event.isTeamEvent ? p.blueFg : p.greenFg,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.location_on_outlined, size: 14, color: p.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  event.venue ?? 'TBA',
                                  style: GoogleFonts.inter(
                                    color: p.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            if (event.eventDate != null) ...[
                              const SizedBox(width: 12),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.access_time_outlined, size: 14, color: p.textMuted),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppUtils.formatDate(event.eventDate!),
                                    style: GoogleFonts.inter(
                                      color: p.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  Widget _buildStepAddParticipants() {
    final p = context.palette;
    final isTeam = _selectedEvent!.isTeamEvent;
    final allSlotsFilled = _participants.every((pt) => pt != null);
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: () => setState(() => _currentStep = 0),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Step 2: Add Participants',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClayCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedEvent!.name,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        isTeam ? 'Team Size: ${_participants.length}' : 'Individual Event',
                        style: GoogleFonts.inter(
                          color: p.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 100,
                        height: 6,
                        decoration: BoxDecoration(
                          color: p.subtle,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: _participants.where((pt) => pt != null).length / _participants.length,
                          child: Container(
                            decoration: BoxDecoration(
                              color: p.iosBlue,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${_participants.where((pt) => pt != null).length}/${_participants.length}',
                        style: GoogleFonts.inter(
                          color: p.iosBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (isTeam) ...[
              ClayCard(
                borderColor: p.greenFg.withValues(alpha: 0.4),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Team Name (Department)',
                      style: GoogleFonts.inter(
                        color: p.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClayInsetCard(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _teamDepartment,
                        dropdownColor: p.card,
                        hint: Text('Select Team Department', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                        items: _branches.map((b) => DropdownMenuItem<String>(
                          value: b,
                          child: Text(
                            _branchDisplayNames[b] ?? b,
                            style: GoogleFonts.inter(color: p.textPrimary, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        )).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _teamDepartment = value;
                              // Clear participants that don't match the new department
                              for (int i = 0; i < _participants.length; i++) {
                                if (_participants[i] != null && _participants[i]!.branch != value) {
                                  _participants[i] = null;
                                }
                              }
                              // Reset active slot index to first empty slot
                              _activeSlotIndex = 0;
                              for (int i = 0; i < _participants.length; i++) {
                                if (_participants[i] == null) {
                                  _activeSlotIndex = i;
                                  break;
                                }
                              }
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            ClayCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTeam ? 'Team Members' : 'Participant',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _participants.length,
                    itemBuilder: (context, index) {
                      final student = _participants[index];
                      final isActive = index == _activeSlotIndex && student == null;
                      final roleName = index == 0 ? 'Captain' : 'Member ${index + 1}';
                      
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ClayCard(
                          color: student != null
                              ? p.greenBg
                              : (isActive ? p.blueBg : p.subtle),
                          borderColor: isActive
                              ? p.iosBlue
                              : (student != null ? p.greenFg.withValues(alpha: 0.35) : null),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: student != null
                                    ? p.greenFg
                                    : (isActive ? p.iosBlue : p.card),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                    color: (student != null || isActive) ? Colors.white : p.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13),
                              ),
                            ),
                            title: Text(
                              student != null 
                                  ? student.name 
                                  : (isActive ? 'Add $roleName' : 'Empty Slot'),
                              style: GoogleFonts.inter(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: student != null
                                    ? p.greenFg
                                    : (isActive ? p.blueFg : p.textSecondary),
                              ),
                            ),
                            subtitle: student != null
                                ? Text('${student.usn} • ${student.branch} • ${student.year} Yr', 
                                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11))
                                : Text(roleName, style: GoogleFonts.inter(color: p.textMuted, fontSize: 11)),
                            trailing: student != null
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(Icons.edit_outlined, color: p.greenFg, size: 20),
                                        onPressed: () => _editStudentBranchAndYear(index),
                                      ),
                                      IconButton(
                                        icon: Icon(Icons.remove_circle_outline_rounded, color: p.redFg, size: 20),
                                        onPressed: () => _removeParticipant(index),
                                      ),
                                    ],
                                  )
                                : null,
                            onTap: () {
                              if (student == null) {
                                setState(() {
                                  _activeSlotIndex = index;
                                  _clearSearchAndForm();
                                });
                              } else {
                                _editStudentBranchAndYear(index);
                              }
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_activeSlotIndex < _participants.length && _participants[_activeSlotIndex] == null) ...[
              ClayCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add ${_selectedEvent!.isTeamEvent ? (_activeSlotIndex == 0 ? "Captain" : "Member ${_activeSlotIndex + 1}") : "Participant"}',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _registrationMode = 0);
                            },
                            child: ClayCard(
                              color: _registrationMode == 0 
                                  ? p.blueBg
                                  : p.subtle,
                              borderColor: _registrationMode == 0 ? p.iosBlue : null,
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.qr_code_scanner_rounded,
                                    color: _registrationMode == 0 ? p.iosBlue : p.textSecondary,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Barcode Scan',
                                    style: GoogleFonts.inter(
                                      color: _registrationMode == 0 ? p.blueFg : p.textSecondary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _registrationMode = 1);
                            },
                            child: ClayCard(
                              color: _registrationMode == 1 
                                  ? p.blueBg
                                  : p.subtle,
                              borderColor: _registrationMode == 1 ? p.iosBlue : null,
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    color: _registrationMode == 1 ? p.iosBlue : p.textSecondary,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Manual Entry',
                                    style: GoogleFonts.inter(
                                      color: _registrationMode == 1 ? p.blueFg : p.textSecondary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _registrationMode == 0 
                        ? _buildBarcodeScanSection()
                        : _buildManualEntrySection(),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (allSlotsFilled)
              ClayButton(
                width: double.infinity,
                height: 50,
                isGhost: false,
                onPressed: () => setState(() => _currentStep = 2),
                child: Text(
                  'Review & Submit',
                  style: GoogleFonts.inter(
                    color: p.accentDarkFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            const SizedBox(height: 120),
          ],
        ),
      );
  }

  Widget _buildBarcodeScanSection() {
    return Column(
      children: [
        SizedBox(
          height: 240,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              color: Colors.black,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_scanEnabled)
                    MobileScanner(
                      onDetect: (capture) {
                        final barcode = capture.barcodes.first;
                        if (barcode.rawValue != null) {
                          final extractedUsn = AppUtils.extractUsnFromScan(barcode.rawValue!);
                          if (extractedUsn.isNotEmpty) {
                            setState(() {
                              _scanEnabled = false;
                              _searchController.text = extractedUsn;
                            });
                            _searchStudents(extractedUsn);
                          }
                        }
                      },
                    ),
                  if (!_scanEnabled)
                    Positioned.fill(
                      child: Container(
                        color: context.palette.card,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.qr_code_scanner, color: context.palette.textMuted, size: 48),
                            const SizedBox(height: 12),
                            Text(
                              'Scanner Stopped',
                              style: GoogleFonts.inter(
                                  color: context.palette.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap the button below to start scanning',
                              style: GoogleFonts.inter(color: context.palette.textSecondary, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ClayButton(
                              width: 160,
                              height: 40,
                              isGhost: false,
                              onPressed: () => setState(() => _scanEnabled = true),
                              child: Text(
                                'Open Scanner',
                                style: GoogleFonts.inter(
                                  color: context.palette.accentDarkFg,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_scanEnabled)
                    Container(
                      width: 240,
                      height: 140,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: LitOpsTokens.fabCoral.withValues(alpha: 0.85),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.qr_code_scanner_rounded, color: LitOpsTokens.fabCoral, size: 32),
                          const SizedBox(height: 6),
                          Text(
                            'Align barcode in frame',
                            style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  if (_searching)
                    Container(
                      color: Colors.black54,
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 12),
                            Text('Fetching details...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ClayTextField(
          controller: _searchController,
          hintText: 'Or enter USN manually...',
          prefixIcon: const Icon(Icons.badge_outlined),
          onChanged: _onSearchChanged,
        ),
        if (_selectedStudentFromSearch != null) ...[
          const SizedBox(height: 16),
          _buildStudentDetailsCard(),
        ] else if (_searchSuggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildSuggestionsList(),
        ],
      ],
    );
  }

  Widget _buildManualEntrySection() {
    final hasSelectedStudent = _selectedStudentFromSearch != null;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClayTextField(
            controller: _searchController,
            hintText: 'Search/Enter USN...',
            prefixIcon: const Icon(Icons.badge_outlined),
            onChanged: (val) {
              if (hasSelectedStudent && val.trim().toUpperCase() != _selectedStudentFromSearch!.usn.toUpperCase()) {
                setState(() {
                  _selectedStudentFromSearch = null;
                  _nameController.clear();
                  _phoneController.clear();
                  _emailController.clear();
                });
              }
              _onSearchChanged(val);
            },
            suffixIcon: hasSelectedStudent
                ? IconButton(
                    icon: Icon(Icons.clear, color: context.palette.textMuted),
                    onPressed: _clearSearchAndForm,
                  )
                : null,
          ),
          if (_searchSuggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildSuggestionsList(),
          ],
          if (hasSelectedStudent) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: context.palette.greenBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.palette.greenFg.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: context.palette.greenFg, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Existing student loaded. Only Branch and Year can be updated.',
                      style: GoogleFonts.inter(color: context.palette.greenFg, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ClayTextField(
            controller: _nameController,
            hintText: 'Student Name (Required)',
            prefixIcon: const Icon(Icons.person_outlined),
            readOnly: hasSelectedStudent,
            validator: (val) => val == null || val.trim().isEmpty ? 'Name is required' : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClayInsetCard(
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _branch,
                    dropdownColor: context.palette.card,
                    hint: Text('Branch', style: GoogleFonts.inter(color: context.palette.textMuted, fontSize: 12)),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    items: _branches.map((b) => DropdownMenuItem<String>(
                      value: b,
                      child: Text(
                        _branchDisplayNames[b] ?? b,
                        style: GoogleFonts.inter(color: context.palette.textPrimary, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    )).toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _branch = value);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClayInsetCard(
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: _year,
                    dropdownColor: context.palette.card,
                    hint: Text('Year', style: GoogleFonts.inter(color: context.palette.textMuted, fontSize: 12)),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                    items: [1, 2, 3, 4].map((y) => DropdownMenuItem<int>(
                      value: y,
                      child: Text(
                        '$y Year',
                        style: GoogleFonts.inter(color: context.palette.textPrimary, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    )).toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _year = value);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClayTextField(
            controller: _phoneController,
            hintText: 'Phone (Optional)',
            prefixIcon: const Icon(Icons.phone_outlined),
            readOnly: hasSelectedStudent,
          ),
          const SizedBox(height: 12),
          ClayTextField(
            controller: _emailController,
            hintText: 'Email (Optional)',
            prefixIcon: const Icon(Icons.email_outlined),
            readOnly: hasSelectedStudent,
          ),
          const SizedBox(height: 16),
          ClayButton(
            width: double.infinity,
            height: 48,
            isGhost: false,
            onPressed: _confirmParticipant,
            child: Text(
              hasSelectedStudent ? 'Update & Add Participant' : 'Add Participant',
              style: GoogleFonts.inter(
                color: context.palette.accentDarkFg,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsList() {
    final p = context.palette;
    return Material(
      color: p.card,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.borderSoft),
        ),
        child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(8),
        itemCount: _searchSuggestions.length,
        separatorBuilder: (context, index) => Divider(height: 1, color: p.borderSoft),
        itemBuilder: (context, index) {
          final student = _searchSuggestions[index];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            leading: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(
                student.usn.length >= 3 ? student.usn.substring(student.usn.length - 3) : student.usn,
                style: GoogleFonts.inter(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
            title: Text(
              student.name,
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: p.textPrimary,
              ),
            ),
            subtitle: Text(
              '${student.usn} • ${_branchDisplayNames[student.branch] ?? student.branch} • ${student.year} Yr',
              style: GoogleFonts.inter(
                color: p.textSecondary,
                fontSize: 10.5,
              ),
            ),
            onTap: () => _selectStudentFromSearch(student),
          );
        },
      ),
    ),
  );
}

  Widget _buildStudentDetailsCard() {
    final student = _selectedStudentFromSearch!;
    final p = context.palette;
    return Column(
      children: [
        ClayCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.greenFg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      student.usn.length >= 3 ? student.usn.substring(student.usn.length - 3) : student.usn,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.name,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          student.usn,
                          style: GoogleFonts.inter(
                            color: p.textSecondary,
                            fontSize: 11.5,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Divider(height: 24, color: p.borderSoft),
              Row(
                children: [
                  Expanded(
                    child: ClayInsetCard(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _branch,
                        dropdownColor: p.card,
                        hint: Text('Branch', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                        items: _branches.map((b) => DropdownMenuItem<String>(
                          value: b,
                          child: Text(
                            _branchDisplayNames[b] ?? b,
                            style: GoogleFonts.inter(color: p.textPrimary, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        )).toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => _branch = value);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ClayInsetCard(
                      borderRadius: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _year,
                        dropdownColor: p.card,
                        hint: Text('Year', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                        items: [1, 2, 3, 4].map((y) => DropdownMenuItem<int>(
                          value: y,
                          child: Text(
                            '$y Year',
                            style: GoogleFonts.inter(color: p.textPrimary, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        )).toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => _year = value);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              if (student.phone != null && student.phone!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.phone_outlined, color: p.textMuted, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      student.phone!,
                      style: GoogleFonts.inter(color: p.textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ClayButton(
          width: double.infinity,
          height: 48,
          isGhost: false,
          onPressed: _confirmParticipant,
          child: Text(
            'Add Participant',
            style: GoogleFonts.inter(
              color: p.accentDarkFg,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepReview() {
    final isTeam = _selectedEvent!.isTeamEvent;
    final p = context.palette;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: () => setState(() => _currentStep = 1),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Step 3: Review & Submit',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClayCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Event',
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _selectedEvent!.name,
                    style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  Divider(height: 24, color: p.borderSoft),
                  if (isTeam) ...[
                    Text(
                      'Team Name',
                      style: GoogleFonts.inter(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _branchDisplayNames[_teamDepartment] ?? _teamDepartment!,
                      style: GoogleFonts.inter(color: p.greenFg, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    Divider(height: 24, color: p.borderSoft),
                  ],
                  Text(
                    isTeam ? 'Team Members' : 'Participant',
                    style: GoogleFonts.inter(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  ..._participants.asMap().entries.map((entry) {
                    final index = entry.key;
                    final student = entry.value!;
                    final role = index == 0 ? '(Captain)' : '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ClayCard(
                        color: p.greenBg,
                        borderColor: p.greenFg.withValues(alpha: 0.35),
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: p.greenFg,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${student.name} $role',
                                    style: GoogleFonts.inter(
                                      color: p.greenFg,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Text(
                                    '${student.usn} • ${student.branch} • ${student.year} Yr',
                                    style: GoogleFonts.inter(
                                      color: p.textSecondary,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ClayButton(
              width: double.infinity,
              height: 52,
              isGhost: false,
              onPressed: _submitting ? null : _submitRegistration,
              child: _submitting
                  ? SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          p.accentDarkFg,
                        ),
                      ),
                    )
                  : Text(
                      'Complete Registration',
                      style: GoogleFonts.inter(
                        color: p.accentDarkFg,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
            ),
            const SizedBox(height: 120),
          ],
        ),
      );
  }
}
