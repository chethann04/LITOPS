import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/enums/enums.dart';
import '../../../core/models/models.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/top_notification.dart';
import '../../auth/providers/auth_provider.dart';
import 'event_detail_screen.dart';
import 'events_screen.dart' show eventsListProvider;
import '../../../core/utils/responsive.dart';

class CreateEventScreen extends ConsumerStatefulWidget {
  final Event? eventToEdit;
  final String? eventId;
  const CreateEventScreen({super.key, this.eventToEdit, this.eventId});

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _rulesController = TextEditingController();
  final _venueController = TextEditingController();
  final _capacityController = TextEditingController();
  final _teamSizeController = TextEditingController(text: '1');

  EventCategory _category = EventCategory.balwaan;
  EventStatus _status = EventStatus.draft;
  DateTime? _eventDate;
  TimeOfDay? _eventTime;
  DateTime? _deadline;
  bool _isTeamEvent = false;
  bool _isLoadingEvent = false;

  @override
  void initState() {
    super.initState();
    if (widget.eventToEdit != null) {
      _loadEventData(widget.eventToEdit!);
    } else if (widget.eventId != null) {
      _fetchAndLoadEvent(widget.eventId!);
    }
  }

  void _loadEventData(Event e) {
    _nameController.text = e.name;
    _descController.text = e.description ?? '';
    _rulesController.text = e.rules ?? '';
    _venueController.text = e.venue ?? '';
    _capacityController.text = e.capacity?.toString() ?? '';
    _teamSizeController.text = e.teamSize.toString();
    _category = e.category;
    _status = e.status;
    _eventDate = e.eventDate;
    _isTeamEvent = e.isTeamEvent;
    _deadline = e.registrationDeadline;

    if (e.eventTime != null) {
      try {
        final parts = e.eventTime!.split(':');
        _eventTime =
            TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      } catch (_) {}
    }
  }

  Future<void> _fetchAndLoadEvent(String id) async {
    setState(() => _isLoadingEvent = true);
    try {
      final client = SupabaseConfig.client;
      final data = await client
          .from(SupabaseTables.events)
          .select()
          .eq('id', id)
          .single();
      final event = Event.fromJson(data);
      if (mounted) {
        setState(() {
          _loadEventData(event);
          _isLoadingEvent = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching event details for editing: $e');
      if (mounted) {
        setState(() => _isLoadingEvent = false);
        AppToast.error(context, 'Failed to load event details: $e');
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _rulesController.dispose();
    _venueController.dispose();
    _capacityController.dispose();
    _teamSizeController.dispose();
    super.dispose();
  }

  Future<void> _saveEvent() async {
    if (!_formKey.currentState!.validate()) return;

    final profile = ref.read(currentProfileProvider);
    if (profile == null) return;

    final data = {
      'title': _nameController.text.trim(),
      'category': _category.value,
      'description': _descController.text.trim().isEmpty
          ? null
          : _descController.text.trim(),
      'rules': _rulesController.text.trim().isEmpty
          ? null
          : _rulesController.text.trim(),
      'venue': _venueController.text.trim().isEmpty
          ? null
          : _venueController.text.trim(),
      'event_date': _eventDate?.toIso8601String().split('T').first,
      'event_time': _eventTime != null
          ? '${_eventTime!.hour.toString().padLeft(2, '0')}:${_eventTime!.minute.toString().padLeft(2, '0')}:00'
          : null,
      'capacity': _capacityController.text.isNotEmpty
          ? int.tryParse(_capacityController.text)
          : null,
      'team_size': int.tryParse(_teamSizeController.text) ?? 1,
      'is_team_event': _isTeamEvent,
      'registration_deadline': _deadline?.toIso8601String(),
      'status': _status.value,
      'created_by': profile.id,
    };

    try {
      final isEdit = widget.eventToEdit != null || widget.eventId != null;
      final id = widget.eventToEdit?.id ?? widget.eventId;
      if (isEdit) {
        final updateData = Map<String, dynamic>.from(data);
        updateData.remove('created_by');
        updateData['updated_at'] = DateTime.now().toIso8601String();

        await SupabaseConfig.client
            .from(SupabaseTables.events)
            .update(updateData)
            .eq('id', id!);

        ref.invalidate(eventDetailProvider(id));
        ref.invalidate(eventsListProvider);

        if (mounted) {
          AppToast.success(context, 'Event updated successfully');
          context.pop();
        }
      } else {
        await SupabaseConfig.client.from(SupabaseTables.events).insert(data);
        ref.invalidate(eventsListProvider);
        if (mounted) {
          AppToast.success(context, 'Event created successfully');
          context.pop();
        }
      }
    } catch (e) {
      debugPrint('Error saving event: $e');
      if (mounted) {
        final isEdit = widget.eventToEdit != null || widget.eventId != null;
        String msg =
            isEdit ? 'Failed to update event' : 'Failed to create event';
        final errStr = e.toString();
        if (errStr.contains('Could not find the table') ||
            errStr.contains('PGRST205')) {
          msg =
              'Database not set up. Please run the schema SQL in Supabase Dashboard > SQL Editor first.';
        } else if (errStr.contains('new row violates row-level security')) {
          msg = 'Permission denied. Your role does not allow modifying events.';
        } else if (errStr.contains('SocketException') ||
            errStr.contains('Network')) {
          msg = 'Network error. Check your internet connection.';
        } else {
          msg = '${isEdit ? "Failed to update" : "Failed to create"} event: $e';
        }
        AppToast.error(context, msg, duration: const Duration(seconds: 5));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.eventToEdit != null || widget.eventId != null;
    final r = context.r;
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      body: SafeArea(
        child: Column(
          children: [
            IosFormHeader(
              centerWidget: IosSegmentedControl<bool>(
                selected: _isTeamEvent,
                options: const [
                  (value: false, label: 'Solo'),
                  (value: true, label: 'Squad'),
                ],
                onChanged: (v) => setState(() => _isTeamEvent = v),
              ),
              onCancel: () => context.pop(),
              onConfirm: _isLoadingEvent ? null : _saveEvent,
              isSaving: _isLoadingEvent,
            ),
            Expanded(
              child: _isLoadingEvent
                  ? const LoadingView()
                  : Form(
                      key: _formKey,
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                            r.w(16), r.h(6), r.w(16), r.listBottomPadding),
                        children: [
                          Padding(
                            padding: EdgeInsets.only(
                                left: r.w(4), bottom: r.h(10)),
                            child: Text(
                              isEdit ? 'Edit Event' : 'New Event',
                              style: GoogleFonts.inter(
                                fontSize: r.sp(22),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          IosGroupedSection(
                            title: 'EVENT DETAILS',
                            dividerIndent: 16,
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(6)),
                                child: TextFormField(
                                  controller: _nameController,
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: r.sp(15),
                                  ),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Event Name *',
                                    hintText: 'Enter event name',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                    hintStyle:
                                        GoogleFonts.inter(color: p.textMuted),
                                  ),
                                  validator: (v) => v == null || v.isEmpty
                                      ? 'Required'
                                      : null,
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(4)),
                                child: DropdownButtonFormField<EventCategory>(
                                  initialValue: _category,
                                  dropdownColor: p.card,
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Category',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                  ),
                                  items: EventCategory.values.map((c) {
                                    return DropdownMenuItem(
                                      value: c,
                                      child: Text(c.label,
                                          style: GoogleFonts.inter()),
                                    );
                                  }).toList(),
                                  onChanged: (v) =>
                                      setState(() => _category = v!),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(4)),
                                child: DropdownButtonFormField<EventStatus>(
                                  initialValue: _status,
                                  dropdownColor: p.card,
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Status',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                  ),
                                  items: EventStatus.values.map((s) {
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(s.label,
                                          style: GoogleFonts.inter()),
                                    );
                                  }).toList(),
                                  onChanged: (v) =>
                                      setState(() => _status = v!),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(6)),
                                child: TextFormField(
                                  controller: _descController,
                                  style: GoogleFonts.inter(color: p.textPrimary),
                                  maxLines: 3,
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Description',
                                    hintText: 'Brief overview of the event',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                    hintStyle:
                                        GoogleFonts.inter(color: p.textMuted),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(6)),
                                child: TextFormField(
                                  controller: _rulesController,
                                  style: GoogleFonts.inter(color: p.textPrimary),
                                  maxLines: 4,
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Rules & Format',
                                    hintText: 'Enter competition rules',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                    hintStyle:
                                        GoogleFonts.inter(color: p.textMuted),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: r.h(18)),
                          IosGroupedSection(
                            title: 'SCHEDULE & VENUE',
                            dividerIndent: 16,
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(6)),
                                child: TextFormField(
                                  controller: _venueController,
                                  style: GoogleFonts.inter(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    labelText: 'Venue',
                                    hintText: 'e.g. Main Auditorium',
                                    labelStyle: GoogleFonts.inter(
                                        color: p.textSecondary,
                                        fontSize: r.sp(12.5)),
                                    hintStyle:
                                        GoogleFonts.inter(color: p.textMuted),
                                  ),
                                ),
                              ),
                              IosListRow(
                                leading: IosSquircleIcon(
                                  icon: Icons.calendar_today_rounded,
                                  backgroundColor: p.iosBlue,
                                ),
                                title: 'Event Date',
                                trailingText: _eventDate != null
                                    ? '${_eventDate!.day}/${_eventDate!.month}/${_eventDate!.year}'
                                    : 'Not set',
                                showChevron: true,
                                onTap: () async {
                                  final date = await showIosDatePickerSheet(
                                    context: context,
                                    title: 'Event Date',
                                    initialDate: _eventDate ?? DateTime.now(),
                                    minimumDate: DateTime(2024),
                                    maximumDate: DateTime(2030),
                                  );
                                  if (date != null) {
                                    setState(() => _eventDate = date);
                                  }
                                },
                              ),
                              IosListRow(
                                leading: IosSquircleIcon(
                                  icon: Icons.access_time_rounded,
                                  backgroundColor: const Color(0xFFFF9500),
                                ),
                                title: 'Event Time',
                                trailingText: _eventTime != null
                                    ? '${_eventTime!.hour.toString().padLeft(2, '0')}:${_eventTime!.minute.toString().padLeft(2, '0')}'
                                    : 'Not set',
                                showChevron: true,
                                onTap: () async {
                                  final time = await showIosTimePickerSheet(
                                    context: context,
                                    title: 'Event Time',
                                    initialTime: _eventTime ?? TimeOfDay.now(),
                                  );
                                  if (time != null) {
                                    setState(() => _eventTime = time);
                                  }
                                },
                              ),
                              IosListRow(
                                leading: IosSquircleIcon(
                                  icon: Icons.timer_outlined,
                                  backgroundColor: LitOpsTokens.iosDestructiveRed,
                                ),
                                title: 'Registration Deadline',
                                trailingText: _deadline != null
                                    ? '${_deadline!.day}/${_deadline!.month}/${_deadline!.year}'
                                    : 'Not set',
                                showChevron: true,
                                onTap: () async {
                                  final date = await showIosDatePickerSheet(
                                    context: context,
                                    title: 'Registration Deadline',
                                    initialDate: _deadline ?? DateTime.now(),
                                    minimumDate: DateTime(2024),
                                    maximumDate: DateTime(2030),
                                  );
                                  if (date != null) {
                                    setState(() => _deadline = date);
                                  }
                                },
                              ),
                            ],
                          ),
                          SizedBox(height: r.h(18)),
                          IosGroupedSection(
                            title: 'PARTICIPATION',
                            dividerIndent: 16,
                            children: [
                              Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: r.w(16), vertical: r.h(6)),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _capacityController,
                                        keyboardType: TextInputType.number,
                                        style: GoogleFonts.inter(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          border: InputBorder.none,
                                          labelText: 'Max Capacity',
                                          hintText: 'Optional',
                                          labelStyle: GoogleFonts.inter(
                                              color: p.textSecondary,
                                              fontSize: r.sp(12.5)),
                                          hintStyle: GoogleFonts.inter(
                                              color: p.textMuted),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 0.6,
                                      height: 36,
                                      margin: EdgeInsets.symmetric(
                                          horizontal: r.w(12)),
                                      color: p.borderSoft,
                                    ),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _teamSizeController,
                                        keyboardType: TextInputType.number,
                                        style: GoogleFonts.inter(
                                          color: p.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        decoration: InputDecoration(
                                          border: InputBorder.none,
                                          labelText: 'Team Size',
                                          hintText: '1',
                                          labelStyle: GoogleFonts.inter(
                                              color: p.textSecondary,
                                              fontSize: r.sp(12.5)),
                                          hintStyle: GoogleFonts.inter(
                                              color: p.textMuted),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IosListRow(
                                leading: const IosSquircleIcon(
                                  icon: Icons.groups_outlined,
                                  backgroundColor: LitOpsTokens.iosGreen,
                                ),
                                title: 'Team Event',
                                subtitle: _isTeamEvent
                                    ? 'Squad registration enabled'
                                    : 'Individual participation',
                                trailing: ClaySwitch(
                                  value: _isTeamEvent,
                                  onChanged: (v) =>
                                      setState(() => _isTeamEvent = v),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: r.h(24)),
                          ClayButton(
                            onPressed: _saveEvent,
                            height: r.h(52),
                            borderRadius: 26,
                            child: Text(
                              isEdit ? 'Update Event' : 'Create Event',
                              style: GoogleFonts.inter(
                                color: p.accentDarkFg,
                                fontWeight: FontWeight.w700,
                                fontSize: r.sp(15),
                              ),
                            ),
                          ),
                          SizedBox(height: r.h(20)),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
