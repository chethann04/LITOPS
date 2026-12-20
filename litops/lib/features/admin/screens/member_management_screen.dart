import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../core/enums/enums.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/supabase/supabase_config.dart';
import '../../../core/supabase/supabase_tables.dart';
import '../../profile/widgets/profile_picture_editor.dart';
import '../providers/admin_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/utils/responsive.dart';

class MemberManagementScreen extends ConsumerStatefulWidget {
  const MemberManagementScreen({super.key});

  @override
  ConsumerState<MemberManagementScreen> createState() => _MemberManagementScreenState();
}

class _MemberManagementScreenState extends ConsumerState<MemberManagementScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(memberListProvider);
    final r = context.r;
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Member Governance',
        showBack: true,
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: EdgeInsets.all(r.w(16.0)),
            child: ClayTextField(
              controller: _searchCtrl,
              hintText: 'Search by name, email or USN...',
              prefixIcon: const Icon(Icons.search_rounded),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.toLowerCase();
                });
              },
            ),
          ),

          // Members list
          Expanded(
            child: membersAsync.when(
              data: (members) {
                final filtered = members.where((m) {
                  final name = m.memberName?.toLowerCase() ?? '';
                  final email = m.memberEmail?.toLowerCase() ?? '';
                  final role = m.role.label.toLowerCase();
                  return name.contains(_searchQuery) ||
                      email.contains(_searchQuery) ||
                      role.contains(_searchQuery);
                }).toList();

                if (filtered.isEmpty) {
                  return EmptyView(
                    icon: Icons.people_outline,
                    title: 'No members found',
                    subtitle: _searchQuery.isNotEmpty
                        ? 'Try searching with different terms.'
                        : 'No users have registered yet.',
                  );
                }

                return ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: r.pagePadding),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final member = filtered[index];
                    return _buildMemberCard(member);
                  },
                );
              },
              loading: () => const LoadingView(message: 'Retrieving club members...'),
              error: (e, _) => ErrorView(
                message: 'Failed to load members: $e',
                onRetry: () => ref.invalidate(memberListProvider),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberCard(ClubMember member) {
    final isSuspended = member.status == MemberStatus.suspended;
    final r = context.r;
    final p = context.palette;

    Color statusColor;
    switch (member.status) {
      case MemberStatus.active:
        statusColor = p.greenFg;
        break;
      case MemberStatus.suspended:
        statusColor = p.redFg;
        break;
      case MemberStatus.inactive:
        statusColor = p.textMuted;
        break;
    }

    return ClayCard(
      margin: EdgeInsets.only(bottom: r.h(12)),
      padding: EdgeInsets.all(r.w(16.0)),
      borderRadius: r.radius(22),
      child: Row(
        children: [
          UserAvatar(
            name: member.memberName ?? '?',
            radius: r.radius(24),
          ),
          SizedBox(width: r.w(16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.memberName ?? 'Unknown User',
                  style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontSize: r.sp(15.5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: r.h(4)),
                Text(
                  member.memberEmail ?? '',
                  style: GoogleFonts.inter(
                    color: p.textSecondary,
                    fontSize: r.sp(12),
                  ),
                ),
                if (member.memberPhone != null && member.memberPhone!.isNotEmpty) ...[
                  SizedBox(height: r.h(4)),
                  Row(
                    children: [
                      Icon(Icons.phone_outlined, size: r.icon(12), color: p.textMuted),
                      SizedBox(width: r.w(4)),
                      Text(
                        member.memberPhone!,
                        style: GoogleFonts.inter(
                          color: p.textMuted,
                          fontSize: r.sp(12),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: r.h(8)),
                Wrap(
                  spacing: r.w(8),
                  runSpacing: r.h(4),
                  children: [
                    StatusChip(
                      label: member.role.label,
                      color: p.blueFg,
                    ),
                    StatusChip(
                      label: member.status.label,
                      color: statusColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
          IosMoreButton(
            size: r.w(36),
            tooltip: 'Member Actions',
            actionsBuilder: (menuCtx) {
              final currentUserRole = ref.read(currentUserRoleProvider);
              final isSuperAdmin = currentUserRole.isSuperAdmin;
              return [
                if (isSuperAdmin)
                  IosMenuAction(
                    label: 'Edit Details',
                    subtitle: 'Name, USN, branch & year',
                    icon: Icons.edit_outlined,
                    hasChevron: true,
                    onTap: () => _handleMenuAction('edit_details', member),
                  ),
                IosMenuAction(
                  label: 'Change Role',
                  subtitle: 'Promote or reassign club role',
                  icon: Icons.manage_accounts_outlined,
                  hasChevron: true,
                  onTap: () => _handleMenuAction('change_role', member),
                ),
                IosMenuAction(
                  label: isSuspended ? 'Reactivate Member' : 'Suspend Member',
                  icon: isSuspended
                      ? Icons.play_arrow_rounded
                      : Icons.pause_circle_outline_rounded,
                  onTap: () => _handleMenuAction(
                      isSuspended ? 'activate' : 'suspend', member),
                ),
                IosMenuAction(
                  label: 'Remove Member',
                  icon: Icons.delete_outline_rounded,
                  isDestructive: true,
                  onTap: () => _handleMenuAction('remove', member),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }

  void _handleMenuAction(String action, ClubMember member) {
    switch (action) {
      case 'edit_details':
        _showEditMemberDetailsDialog(member);
        break;
      case 'change_role':
        _showChangeRoleDialog(member);
        break;
      case 'suspend':
        _showSuspendDialog(member);
        break;
      case 'activate':
        _confirmReactivate(member);
        break;
      case 'remove':
        _confirmRemove(member);
    }
  }

  Future<String?> _pickAndEditPhotoForUser(BuildContext context, String targetUserId) async {
    final ImagePicker picker = ImagePicker();
    final p = context.palette;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: p.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Material(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: Icon(Icons.photo_library_rounded, color: p.textPrimary),
                title: Text('Choose from Gallery', style: GoogleFonts.inter(color: p.textPrimary)),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_rounded, color: p.textPrimary),
                title: Text('Take Photo', style: GoogleFonts.inter(color: p.textPrimary)),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return null;

    final XFile? imageFile = await picker.pickImage(source: source);
    if (imageFile == null) return null;

    if (!context.mounted) return null;

    final Uint8List? croppedBytes = await ProfilePictureEditor.show(context, imageFile);
    if (croppedBytes == null) return null;

    if (!context.mounted) return null;

    // Show loading spinner
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: CircularProgressIndicator(color: LitColors.ember),
      ),
    );

    try {
      final String imageUrl = await ref
          .read(authStateProvider.notifier)
          .uploadProfileImage(croppedBytes, targetUserId);
      if (context.mounted) Navigator.pop(context); // close loader
      return imageUrl;
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // close loader
        AppToast.error(context, 'Failed to upload photo: $e');
      }
      return null;
    }
  }

  void _showEditMemberDetailsDialog(ClubMember member) {
    showDialog(
      context: context,
      builder: (context) {
        Profile? loadedProfile;
        bool isLoading = true;
        String? fetchError;

        TextEditingController? nameCtrl;
        TextEditingController? emailCtrl;
        TextEditingController? phoneCtrl;
        TextEditingController? usnCtrl;
        TextEditingController? branchCtrl;
        TextEditingController? deptCtrl;
        TextEditingController? permCtrl;
        
        DateTime? selectedDob;
        int? selectedYear;
        UserRole? selectedRole;
        bool? selectedIsActive;
        String? newPhotoUrl;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (isLoading && fetchError == null) {
              Future.microtask(() async {
                try {
                  final data = await SupabaseConfig.client
                      .from(SupabaseTables.profiles)
                      .select()
                      .eq('id', member.userId)
                      .single();
                  setDialogState(() {
                    loadedProfile = Profile.fromJson(data);
                    isLoading = false;
                  });
                } catch (e) {
                  setDialogState(() {
                    fetchError = e.toString();
                    isLoading = false;
                  });
                }
              });
            }

            final p = context.palette;
            if (isLoading) {
              return AlertDialog(
                backgroundColor: p.card,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: p.iosBlue),
                    const SizedBox(height: 16),
                    Text('Fetching profile details...', style: GoogleFonts.inter(color: p.textPrimary)),
                  ],
                ),
              );
            }

            if (fetchError != null) {
              return AlertDialog(
                backgroundColor: p.card,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
                title: Text('Error', style: GoogleFonts.inter(color: p.redFg, fontWeight: FontWeight.w700)),
                content: Text(fetchError!, style: GoogleFonts.inter(color: p.textSecondary)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Close', style: GoogleFonts.inter(color: p.textSecondary)),
                  ),
                ],
              );
            }

            if (loadedProfile != null && nameCtrl == null) {
              final prof = loadedProfile!;
              nameCtrl = TextEditingController(text: prof.fullName);
              emailCtrl = TextEditingController(text: prof.email);
              phoneCtrl = TextEditingController(text: prof.phone ?? '');
              usnCtrl = TextEditingController(text: prof.usn ?? '');
              branchCtrl = TextEditingController(text: prof.branch ?? '');
              deptCtrl = TextEditingController(text: prof.department ?? '');
              permCtrl = TextEditingController(text: prof.customPermissions.join(', '));
              selectedDob = prof.dateOfBirth;
              selectedYear = prof.year;
              selectedRole = prof.role;
              selectedIsActive = prof.isActive;
              newPhotoUrl = prof.photoUrl;
            }

            return AlertDialog(
              backgroundColor: p.card,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.borderStrong)),
              title: Text(
                'Edit Member Details',
                style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w700),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Avatar Picker Section
                    Center(
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: p.subtle,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.borderStrong, width: 2),
                              image: (newPhotoUrl != null && !newPhotoUrl!.startsWith('avatar:'))
                                  ? DecorationImage(
                                      image: NetworkImage(newPhotoUrl!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: (newPhotoUrl == null || newPhotoUrl!.startsWith('avatar:'))
                                ? Icon(Icons.person_rounded, size: 40, color: p.textMuted)
                                : null,
                          ),
                          GestureDetector(
                            onTap: () async {
                              final url = await _pickAndEditPhotoForUser(context, member.userId);
                              if (url != null) {
                                setDialogState(() {
                                  newPhotoUrl = url;
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: p.iosBlue,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.edit_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: nameCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Name',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: emailCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Email',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Phone',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: usnCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'USN',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: branchCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Branch',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: deptCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Department',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: permCtrl,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Permissions (comma separated)',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // DOB Picker
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Date of Birth', style: GoogleFonts.inter(color: p.textMuted, fontSize: 12)),
                      subtitle: Text(
                        selectedDob != null ? DateFormat('yyyy-MM-dd').format(selectedDob!) : 'Not set',
                        style: GoogleFonts.inter(color: p.textPrimary, fontSize: 15),
                      ),
                      trailing: Icon(Icons.calendar_month_rounded, color: p.iosBlue),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDob ?? DateTime(2004, 1, 1),
                          firstDate: DateTime(1980),
                          lastDate: DateTime.now(),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: Theme.of(context).brightness == Brightness.dark
                                    ? ColorScheme.dark(
                                        primary: p.iosBlue,
                                        onPrimary: Colors.white,
                                        surface: p.card,
                                        onSurface: p.textPrimary,
                                      )
                                    : ColorScheme.light(
                                        primary: p.iosBlue,
                                        onPrimary: Colors.white,
                                        surface: p.card,
                                        onSurface: p.textPrimary,
                                      ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDob = picked;
                          });
                        }
                      },
                    ),
                    Divider(color: p.borderSoft),

                    // Year Dropdown
                    DropdownButtonFormField<int>(
                      initialValue: selectedYear,
                      dropdownColor: p.card,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Academic Year',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                      items: [1, 2, 3, 4].map((y) {
                        return DropdownMenuItem<int>(
                          value: y,
                          child: Text(['1st Year', '2nd Year', '3rd Year', '4th Year'][y - 1]),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setDialogState(() {
                          selectedYear = val;
                        });
                      },
                    ),
                    const SizedBox(height: 12),

                    // Role Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: selectedRole?.value,
                      dropdownColor: p.card,
                      style: GoogleFonts.inter(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Role/Post',
                        labelStyle: GoogleFonts.inter(color: p.textMuted),
                      ),
                      items: UserRole.values.map((r) {
                        return DropdownMenuItem<String>(
                          value: r.value,
                          child: Text(r.label),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedRole = UserRole.fromString(val);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    // Account Status Toggle
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Account Status', style: GoogleFonts.inter(color: p.textPrimary, fontSize: 14)),
                      subtitle: Text(
                        selectedIsActive == true ? 'Enabled' : 'Disabled',
                        style: GoogleFonts.inter(color: selectedIsActive == true ? p.greenFg : p.redFg, fontSize: 12),
                      ),
                      value: selectedIsActive ?? true,
                      activeThumbColor: p.iosBlue,
                      onChanged: (val) {
                        setDialogState(() {
                          selectedIsActive = val;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: GoogleFonts.inter(color: p.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    try {
                      final perms = permCtrl!.text
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList();

                      await ref.read(adminControllerProvider).updateMemberDetails(
                            userId: member.userId,
                            memberName: nameCtrl!.text.trim(),
                            memberEmail: emailCtrl!.text.trim(),
                            memberPhone: phoneCtrl!.text.trim(),
                            dob: selectedDob,
                            usn: usnCtrl!.text.trim(),
                            branch: branchCtrl!.text.trim(),
                            department: deptCtrl!.text.trim(),
                            year: selectedYear,
                            role: selectedRole,
                            isActive: selectedIsActive,
                            customPermissions: perms,
                            photoUrl: newPhotoUrl,
                          );
                      showTopNotification(context, 'Member details updated successfully', type: NotificationType.success);
                    } catch (e) {
                      showTopNotification(context, 'Failed to update details: $e', type: NotificationType.error);
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showChangeRoleDialog(ClubMember member) {
    UserRole selectedRole = member.role;
    final currentUserRole = ref.read(currentUserRoleProvider);
    final isSuperAdmin = currentUserRole.isSuperAdmin;
    
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
          title: Text(
            'Change Member Role',
            style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Update role for ${member.memberName ?? "user"}',
                    style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.subtle,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.borderSoft),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedRole.value,
                        dropdownColor: p.card,
                        isExpanded: true,
                        style: GoogleFonts.inter(color: p.textPrimary),
                        onChanged: (String? newVal) {
                          if (newVal != null) {
                            setDialogState(() {
                              selectedRole = UserRole.fromString(newVal);
                            });
                          }
                        },
                        items: () {
                          if (isSuperAdmin) {
                            // Super admin can choose ANY role
                            return UserRole.values.map((r) => DropdownMenuItem<String>(
                              key: ValueKey(r.value),
                              value: r.value,
                              child: Text(r.label, style: GoogleFonts.inter(color: p.textPrimary)),
                            )).toList();
                          } else {
                            // Regular admin logic
                            final memberYear = member.memberYear;
                            List<UserRole> availableRoles;
                            if (memberYear == 1) {
                              availableRoles = [UserRole.juniorWing];
                            } else if (memberYear == 2) {
                              availableRoles = [UserRole.assistantCoordinator];
                            } else {
                              availableRoles = UserRole.values.where((r) =>
                                r != UserRole.superAdmin &&
                                r != UserRole.juniorWing &&
                                r != UserRole.assistantCoordinator).toList();
                            }
                            return availableRoles.map((r) => DropdownMenuItem<String>(
                              key: ValueKey(r.value),
                              value: r.value,
                              child: Text(r.label, style: GoogleFonts.inter(color: p.textPrimary)),
                            )).toList();
                          }
                        }(),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: p.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await ref.read(adminControllerProvider).updateMemberRole(
                        member.id,
                        member.userId,
                        selectedRole,
                      );
                  showTopNotification(context, 'Member role updated successfully', type: NotificationType.success);
                } catch (e) {
                  showTopNotification(context, 'Failed to update role: $e', type: NotificationType.error);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showSuspendDialog(ClubMember member) {
    final reasonCtrl = TextEditingController();
    final p = context.palette;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.borderStrong)),
          title: Text(
            'Suspend Member',
            style: GoogleFonts.inter(color: p.textPrimary, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Provide suspension details for ${member.memberName}',
                style: GoogleFonts.inter(color: p.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              ClayTextField(
                controller: reasonCtrl,
                hintText: 'Enter reason for suspension...',
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: p.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                final reason = reasonCtrl.text.trim();
                if (reason.isEmpty) return;
                Navigator.pop(context);
                try {
                  await ref.read(adminControllerProvider).updateMemberStatus(
                        member.id,
                        member.userId,
                        MemberStatus.suspended,
                        reason: reason,
                      );
                  showTopNotification(context, 'Member suspended successfully', type: NotificationType.warning);
                } catch (e) {
                  showTopNotification(context, 'Failed to suspend member: $e', type: NotificationType.error);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: p.redFg,
                foregroundColor: Colors.white,
              ),
              child: const Text('Suspend'),
            ),
          ],
        );
      },
    );
  }

  void _confirmReactivate(ClubMember member) {
    ConfirmDialog.show(
      context,
      title: 'Reactivate Member',
      message: 'Are you sure you want to reactivate ${member.memberName}?',
      confirmText: 'Reactivate',
      confirmColor: Colors.green,
      onConfirm: () async {
        try {
          await ref.read(adminControllerProvider).updateMemberStatus(
                member.id,
                member.userId,
                MemberStatus.active,
              );
          showTopNotification(context, 'Member reactivated successfully', type: NotificationType.success);
        } catch (e) {
          showTopNotification(context, 'Failed to reactivate: $e', type: NotificationType.error);
        }
      },
    );
  }

  void _confirmRemove(ClubMember member) {
    ConfirmDialog.show(
      context,
      title: 'Remove Member',
      message: 'Are you sure you want to permanently remove ${member.memberName}? '
          'This will delete their account and all associated data, preventing them from logging in.',
      confirmText: 'Remove',
      confirmColor: Colors.redAccent,
      onConfirm: () async {
        try {
          await ref.read(adminControllerProvider).removeMember(member.id, member.userId);
          showTopNotification(context, 'Member removed successfully', type: NotificationType.success);
        } catch (e) {
          showTopNotification(context, 'Failed to remove member: $e', type: NotificationType.error);
        }
      },
    );
  }
}
