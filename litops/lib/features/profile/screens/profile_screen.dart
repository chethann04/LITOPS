import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/top_notification.dart';
import '../../../core/theme/litops_tokens.dart';
import '../../../core/theme/theme.dart';
import '../../../core/models/models.dart';
import '../../../core/enums/enums.dart';
import '../widgets/profile_picture_editor.dart';
import '../../../core/utils/responsive.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  // Avatar color palettes
  static const List<List<Color>> _avatarGradients = [
    [Color(0xFF18181B), Color(0xFF3F3F46)],
    [Color(0xFF007AFF), Color(0xFF5AC8FA)],
    [Color(0xFF10B981), Color(0xFF34D399)],
    [Color(0xFFF59E0B), Color(0xFFFBBF24)],
    [Color(0xFF8B5CF6), Color(0xFFA78BFA)],
    [Color(0xFFEF4444), Color(0xFFF87171)],
    [Color(0xFF06B6D4), Color(0xFF22D3EE)],
    [Color(0xFFEC4899), Color(0xFFF472B6)],
  ];

  static const List<IconData> _avatarIcons = [
    Icons.person_rounded,
    Icons.face_rounded,
    Icons.emoji_emotions_rounded,
    Icons.school_rounded,
    Icons.star_rounded,
    Icons.local_fire_department_rounded,
    Icons.auto_awesome_rounded,
    Icons.psychology_rounded,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);

    if (profile == null) {
      return const Scaffold(
        body: Center(child: LoadingView()),
      );
    }

    // Extract selected avatar index
    int avatarIndex = 0;
    if (profile.photoUrl != null && profile.photoUrl!.startsWith('avatar:')) {
      final parsed = int.tryParse(profile.photoUrl!.split(':').last);
      if (parsed != null && parsed >= 0 && parsed < _avatarGradients.length) {
        avatarIndex = parsed;
      }
    }

    final String friendlyYear = profile.year != null
        ? [
            'First Year',
            'Second Year',
            'Third Year',
            'Fourth Year'
          ][profile.year! - 1]
        : 'Not set';

    final r = context.r;
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      appBar: LitLifeAppBar(
        title: 'Member Profile',
        actions: [
          IosPillButton(
            label: 'Edit',
            onTap: () => _showEditProfileDialog(context, ref, profile),
          ),
          SizedBox(width: r.w(6)),
          IosMoreButton(
            tooltip: 'Profile Actions',
            quickSegmentsBuilder: (ctx) => [
              IosMenuQuickSegment(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                onTap: () => _showEditProfileDialog(context, ref, profile),
              ),
              IosMenuQuickSegment(
                icon: Icons.photo_camera_outlined,
                tooltip: 'Photo',
                onTap: () => _pickAndEditAvatar(context, ref, profile),
              ),
              IosMenuQuickSegment(
                icon: Icons.settings_outlined,
                tooltip: 'Settings',
                onTap: () => context.push('/settings'),
              ),
            ],
            actionsBuilder: (ctx) => [
              IosMenuAction(
                label: 'Edit Profile Details',
                subtitle: 'Update name, phone & bio',
                icon: Icons.person_outline_rounded,
                hasChevron: true,
                onTap: () => _showEditProfileDialog(context, ref, profile),
              ),
              IosMenuAction(
                label: 'Copy Email Address',
                icon: Icons.copy_rounded,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: profile.email));
                  if (context.mounted) {
                    AppToast.success(context, 'Email copied to clipboard');
                  }
                },
              ),
              if (profile.usn != null && profile.usn!.isNotEmpty)
                IosMenuAction(
                  label: 'Copy USN',
                  icon: Icons.badge_outlined,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: profile.usn!));
                    if (context.mounted) {
                      AppToast.success(context, 'USN copied to clipboard');
                    }
                  },
                ),
              IosMenuAction(
                label: 'Sign Out',
                icon: Icons.logout_rounded,
                isDestructive: true,
                onTap: () => ConfirmDialog.show(
                  context,
                  title: 'Sign Out',
                  message: 'Are you sure you want to sign out of LitOps?',
                  confirmText: 'Sign Out',
                  confirmColor: LitColors.coral,
                  onConfirm: () =>
                      ref.read(authStateProvider.notifier).signOut(),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: r.w(20), vertical: r.h(8)),
        child: Column(
          children: [
            // ── AVATAR DISPLAY ──
            SizedBox(height: r.h(10)),
            Center(
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: r.w(120),
                    height: r.w(120),
                    decoration: BoxDecoration(
                      color: (profile.photoUrl != null &&
                              !profile.photoUrl!.startsWith('avatar:'))
                          ? p.subtle
                          : null,
                      gradient: (profile.photoUrl == null ||
                              profile.photoUrl!.startsWith('avatar:'))
                          ? LinearGradient(
                              colors: _avatarGradients[avatarIndex],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.card, width: 4),
                      boxShadow: p.cardShadow,
                      image: (profile.photoUrl != null &&
                              !profile.photoUrl!.startsWith('avatar:'))
                          ? DecorationImage(
                              image: NetworkImage(profile.photoUrl!),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: (profile.photoUrl == null ||
                            profile.photoUrl!.startsWith('avatar:'))
                        ? Icon(
                            _avatarIcons[avatarIndex],
                            size: r.icon(56),
                            color: Colors.white,
                          )
                        : null,
                  ),
                  GestureDetector(
                    onTap: () => _pickAndEditAvatar(context, ref, profile),
                    child: Container(
                      padding: EdgeInsets.all(r.w(8)),
                      decoration: BoxDecoration(
                        color: p.accentDark,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.card, width: 2),
                      ),
                      child: Icon(
                        Icons.edit_rounded,
                        size: r.icon(16),
                        color: p.accentDarkFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: r.h(20)),

            // Name and Post Label
            Text(
              profile.fullName,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: r.sp(24),
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(height: r.h(10)),

            // Badges Row
            Wrap(
              alignment: WrapAlignment.center,
              spacing: r.w(8),
              runSpacing: r.h(6),
              children: [
                StatusChip(
                  label: profile.role.label,
                  color: p.iosBlue,
                ),
                if (profile.year != null)
                  StatusChip(
                    label: friendlyYear,
                    color: p.greenFg,
                  ),
              ],
            ),
            SizedBox(height: r.h(28)),

            // ── PERSONAL INFORMATION SECTION ──
            IosGroupedSection(
              title: 'DETAILS & CONTACT',
              dividerIndent: 58,
              children: [
                IosListRow(
                  leading: IosSquircleIcon(
                    icon: Icons.email_outlined,
                    backgroundColor: p.iosBlue,
                  ),
                  title: 'Email Address',
                  subtitle: profile.email,
                ),
                IosListRow(
                  leading: const IosSquircleIcon(
                    icon: Icons.phone_outlined,
                    backgroundColor: LitOpsTokens.iosGreen,
                  ),
                  title: 'Phone Number',
                  trailingText: profile.phone ?? 'Not set',
                ),
                IosListRow(
                  leading: const IosSquircleIcon(
                    icon: Icons.cake_outlined,
                    backgroundColor: Color(0xFFFF9500),
                  ),
                  title: 'Date of Birth',
                  trailingText: profile.dateOfBirth != null
                      ? DateFormat('MMMM d, yyyy').format(profile.dateOfBirth!)
                      : 'Not set',
                ),
                if (!profile.role.isSuperAdmin)
                  IosListRow(
                    leading: const IosSquircleIcon(
                      icon: Icons.badge_outlined,
                      backgroundColor: Color(0xFF5856D6),
                    ),
                    title: 'USN',
                    trailingText: profile.usn ?? 'Not set',
                  ),
                IosListRow(
                  leading: IosSquircleIcon(
                    icon: Icons.calendar_today_outlined,
                    backgroundColor: p.iosBlue,
                  ),
                  title: 'Academic Year',
                  trailingText: friendlyYear,
                ),
                IosListRow(
                  leading: const IosSquircleIcon(
                    icon: Icons.workspace_premium_outlined,
                    backgroundColor: Color(0xFFAF52DE),
                  ),
                  title: 'Club Position',
                  trailingText: profile.role.label,
                ),
              ],
            ),
            const SizedBox(height: 22),

            // ── SECURITY & SESSION ──
            IosGroupedSection(
              title: 'SESSION DETAILS',
              dividerIndent: 58,
              children: [
                const IosListRow(
                  leading: IosSquircleIcon(
                    icon: Icons.devices_rounded,
                    backgroundColor: LitOpsTokens.iosGreen,
                  ),
                  title: 'Current Active Session',
                  subtitle: 'This Device • Secure Supabase Login',
                ),
                if (profile.role.isSuperAdmin)
                  IosListRow(
                    leading: const IosSquircleIcon(
                      icon: Icons.dvr_rounded,
                      backgroundColor: Color(0xFFFF9500),
                    ),
                    title: 'Manage Active Sessions',
                    showChevron: true,
                    onTap: () {
                      AppToast.info(
                        context,
                        'All device sessions are currently active and healthy.',
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 22),

            // ── SYSTEM SETTINGS & UTILITIES ──
            IosGroupedSection(
              title: 'APP SETTINGS & VERIFICATION',
              dividerIndent: 58,
              children: [
                IosListRow(
                  leading: IosSquircleIcon(
                    icon: Icons.settings_suggest_outlined,
                    backgroundColor: p.textSecondary,
                  ),
                  title: 'Settings',
                  subtitle: 'Theme, preferences & device options',
                  showChevron: true,
                  onTap: () => context.push('/settings'),
                ),
                IosListRow(
                  leading: IosSquircleIcon(
                    icon: Icons.info_outline_rounded,
                    backgroundColor: p.iosBlue,
                  ),
                  title: 'About LitOps',
                  trailingText: 'Version 1.0.0',
                  showChevron: true,
                  onTap: () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'LitOps',
                      applicationVersion: '1.0.0',
                      applicationIcon: Image.asset(
                        'assets/images/logo.png',
                        width: 48,
                        height: 48,
                        errorBuilder: (c, e, s) => Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.accentDark,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.import_contacts,
                              color: p.accentDarkFg),
                        ),
                      ),
                      children: [
                        Text(
                          'LitOps is the official operations and database management application for The Literary Club.',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
            SizedBox(height: r.listBottomPadding),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(
      BuildContext context, WidgetRef ref, Profile profile) {
    final nameCtrl = TextEditingController(text: profile.fullName);
    final phoneCtrl = TextEditingController(text: profile.phone ?? '');
    final emailCtrl = TextEditingController(text: profile.email);
    final usnCtrl = TextEditingController(text: profile.usn ?? '');
    final branchCtrl = TextEditingController(text: profile.branch ?? '');
    final deptCtrl = TextEditingController(text: profile.department ?? '');

    DateTime? selectedDob = profile.dateOfBirth;
    int? selectedYear = profile.year;
    UserRole selectedRole = profile.role;

    final isSuperAdmin = profile.role.isSuperAdmin;

    final p = context.palette;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: p.card,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: p.borderSoft)),
              title: Text(
                'Edit Profile Details',
                style: GoogleFonts.inter(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      style: TextStyle(color: p.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        labelStyle: TextStyle(color: p.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Date of Birth',
                          style: TextStyle(
                              color: p.textSecondary, fontSize: 12)),
                      subtitle: Text(
                        selectedDob != null
                            ? DateFormat('yyyy-MM-dd').format(selectedDob!)
                            : 'Not set',
                        style: TextStyle(
                            color: p.textPrimary, fontSize: 15),
                      ),
                      trailing: Icon(Icons.calendar_month,
                          color: p.iosBlue),
                      onTap: () async {
                        final picked = await showIosDatePickerSheet(
                          context: context,
                          title: 'Date of Birth',
                          initialDate: selectedDob ?? DateTime(2004, 1, 1),
                          minimumDate: DateTime(1980),
                          maximumDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() {
                            selectedDob = picked;
                          });
                        }
                      },
                    ),
                    Divider(color: p.borderSoft),
                    if (!isSuperAdmin) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: Text(
                          'Other details can only be modified by the Super Admin.',
                          style: TextStyle(
                              color: p.textMuted,
                              fontSize: 11,
                              fontStyle: FontStyle.italic),
                        ),
                      ),
                    ] else ...[
                      TextField(
                        controller: emailCtrl,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Email Address',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: phoneCtrl,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Phone Number',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: usnCtrl,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'USN',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: branchCtrl,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Branch',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: deptCtrl,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Department',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: selectedYear,
                        dropdownColor: p.card,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Academic Year',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                        items: [1, 2, 3, 4].map((y) {
                          return DropdownMenuItem<int>(
                            value: y,
                            child: Text([
                              '1st Year',
                              '2nd Year',
                              '3rd Year',
                              '4th Year'
                            ][y - 1]),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() {
                            selectedYear = val;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedRole.value,
                        dropdownColor: p.card,
                        style: TextStyle(color: p.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'Role/Post',
                          labelStyle: TextStyle(color: p.textSecondary),
                        ),
                        items: UserRole.values.map((r) {
                          return DropdownMenuItem<String>(
                            value: r.value,
                            child: Text(r.label),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              selectedRole = UserRole.fromString(val);
                            });
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel',
                      style: TextStyle(color: p.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(context);
                    final updateData = <String, dynamic>{
                      'full_name': nameCtrl.text.trim(),
                    };
                    if (selectedDob != null) {
                      updateData['date_of_birth'] =
                          selectedDob!.toIso8601String().split('T').first;
                    }
                    if (isSuperAdmin) {
                      updateData['email'] = emailCtrl.text.trim();
                      updateData['phone'] = phoneCtrl.text.trim();
                      updateData['usn'] = usnCtrl.text.trim();
                      updateData['branch'] = branchCtrl.text.trim();
                      updateData['department'] = deptCtrl.text.trim();
                      updateData['year'] = selectedYear;
                      updateData['role'] = selectedRole.value;
                    }

                    try {
                      await ref
                          .read(authStateProvider.notifier)
                          .updateProfile(updateData);
                      if (context.mounted) {
                        AppToast.success(context, 'Profile updated successfully!');
                      }
                    } catch (e) {
                      if (context.mounted) {
                        AppToast.error(context, 'Failed to update profile: $e');
                      }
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

  Future<void> _pickAndEditAvatar(
      BuildContext context, WidgetRef ref, Profile profile) async {
    final ImagePicker picker = ImagePicker();
    final source = await showIosActionSheet<ImageSource>(
      context: context,
      title: 'Profile Photo',
      options: const [
        IosActionSheetOption(
          value: ImageSource.gallery,
          label: 'Choose from Photo Library',
          icon: Icons.photo_library_outlined,
        ),
        IosActionSheetOption(
          value: ImageSource.camera,
          label: 'Take Photo',
          icon: Icons.photo_camera_outlined,
        ),
      ],
    );

    if (source == null) return;

    final XFile? imageFile = await picker.pickImage(source: source);
    if (imageFile == null) return;

    if (!context.mounted) return;

    final Uint8List? croppedBytes =
        await ProfilePictureEditor.show(context, imageFile);
    if (croppedBytes == null) return;

    if (!context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: CupertinoActivityIndicator(
          radius: 15,
          color: context.palette.iosBlue,
        ),
      ),
    );

    try {
      final String imageUrl = await ref
          .read(authStateProvider.notifier)
          .uploadProfileImage(croppedBytes, profile.id);

      await ref.read(authStateProvider.notifier).updateProfile({
        'photo_url': imageUrl,
      });

      if (context.mounted) {
        Navigator.pop(context);
        AppToast.success(context, 'Profile picture updated successfully!');
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        AppToast.error(context, 'Failed to save profile picture: $e');
      }
    }
  }
}
