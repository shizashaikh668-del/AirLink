import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/app_icons.dart';
import '../core/app_theme.dart';
import '../core/identity_manager.dart';
import '../services/offline/p2p_service.dart';

class AirLinkTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final List<Widget>? actions;
  final bool showIdentityPill;

  const AirLinkTopBar({
    super.key,
    this.title,
    this.actions,
    this.showIdentityPill = true,
  });

  @override
  Size get preferredSize => const Size.fromHeight(62);

  static void showEditIdentityDialog(BuildContext context) {
    final nameCtrl = TextEditingController(text: IdentityManager.deviceName);
    final idCtrl = TextEditingController(text: IdentityManager.airLinkId);
    final bioCtrl = TextEditingController(text: IdentityManager.bioStatus);
    String selectedPhotoPath = IdentityManager.avatarPath;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final hasPhoto = selectedPhotoPath.isNotEmpty &&
                File(selectedPhotoPath).existsSync();

            Future<void> pickPhoto() async {
              final res = await FilePicker.platform.pickFiles(
                type: FileType.image,
                allowMultiple: false,
              );
              if (res != null &&
                  res.files.isNotEmpty &&
                  res.files.first.path != null) {
                setModalState(() {
                  selectedPhotoPath = res.files.first.path!;
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.cardBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Edit Your AirLink Profile',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Update Photo, Name, Custom ID & Bio for Radar & Chats',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Profile Photo Picker Circle
                    GestureDetector(
                      onTap: pickPhoto,
                      child: Stack(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0D6EFD), Color(0xFF38BDF8)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                                width: 2.2,
                              ),
                              image: hasPhoto
                                  ? DecorationImage(
                                      image: FileImage(File(selectedPhotoPath)),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: hasPhoto
                                ? null
                                : const Center(
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: 40,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppTheme.brandBlue,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: AppTheme.surfaceDark, width: 2),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: pickPhoto,
                          icon: const Icon(Icons.photo_library_rounded,
                              size: 16, color: Color(0xFF38BDF8)),
                          label: Text(
                            hasPhoto ? 'Change Photo' : 'Add Profile Photo',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                        if (hasPhoto)
                          TextButton.icon(
                            onPressed: () {
                              setModalState(() => selectedPhotoPath = '');
                            },
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 16, color: Color(0xFFF87171)),
                            label: const Text(
                              'Remove',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFF87171),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Display Name Input
                    TextField(
                      controller: nameCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Your Display Name',
                        prefixIcon: const Icon(Icons.badge_rounded,
                            color: Color(0xFF60A5FA), size: 20),
                        labelStyle: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                        filled: true,
                        fillColor: AppTheme.surfaceElevated,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Custom AirLink ID Input
                    TextField(
                      controller: idCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'Unique AirLink ID (e.g. Sajid125)',
                        prefixIcon: const Icon(Icons.alternate_email_rounded,
                            color: Color(0xFF38BDF8), size: 20),
                        labelStyle: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                        filled: true,
                        fillColor: AppTheme.surfaceElevated,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Bio / Status Input
                    TextField(
                      controller: bioCtrl,
                      maxLength: 60,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 13.5),
                      decoration: InputDecoration(
                        labelText: 'Bio / Status (Visible on Radar & Profile)',
                        prefixIcon: const Icon(Icons.info_outline_rounded,
                            color: Color(0xFFA855F7), size: 20),
                        labelStyle: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                        filled: true,
                        fillColor: AppTheme.surfaceElevated,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await IdentityManager.setAvatarPath(
                              selectedPhotoPath);
                          await IdentityManager.setDeviceName(nameCtrl.text);
                          await IdentityManager.setCustomAirLinkId(
                              idCtrl.text);
                          await IdentityManager.setBioStatus(bioCtrl.text);
                          await P2PService.instance.refreshIdentity();

                          if (ctx.mounted) Navigator.pop(ctx);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Profile Updated: ${IdentityManager.deviceName} (${IdentityManager.airLinkId})',
                                  style: const TextStyle(color: Colors.white),
                                ),
                                backgroundColor: const Color(0xFF1E293B),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.brandBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_rounded, size: 19),
                        label: const Text(
                          'Save Profile & Update Radar',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: IdentityManager.version,
      builder: (context, _, __) {
        return AppBar(
          automaticallyImplyLeading: false,
          titleSpacing: 16,
          title: Row(
            children: [
              AppIcons.svg(AppIcons.brandLogoPath, size: 28),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title ?? 'AirLink',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.circle,
                          size: 7, color: AppTheme.statusGreen),
                      const SizedBox(width: 5),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 145),
                        child: Text(
                          IdentityManager.deviceName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.statusGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Spacer(),
              if (showIdentityPill)
                GestureDetector(
                  onTap: () => showEditIdentityDialog(context),
                  onLongPress: () {
                    Clipboard.setData(
                        ClipboardData(text: IdentityManager.airLinkId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Copied AirLink ID: ${IdentityManager.airLinkId}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        backgroundColor: const Color(0xFF1E293B),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 110),
                          child: Text(
                            IdentityManager.airLinkId,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.edit_rounded,
                            size: 12, color: Color(0xFF60A5FA)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          actions: actions,
        );
      },
    );
  }
}