import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/profile.dart';
import '../../data/providers.dart';
import '../admin/admin_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploading = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    if (profile == null) {
      return const LoadingView(message: 'Loading profile');
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              _PhotoAvatar(
                profile: profile,
                busy: _uploading,
                onTap: _uploading ? null : _editPhoto,
              ),
              const SizedBox(height: 6),
              Text(
                'Tap photo to change',
                style: AppTypography.caption(size: 11),
              ),
              const SizedBox(height: 12),
              Text(profile.fullName, style: AppTypography.h2()),
              const SizedBox(height: 3),
              Text(
                profile.employeeCode,
                style: AppTypography.mono(size: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  profile.isAdmin ? StatusChip.admin : StatusChip.employee,
                  if (profile.position != null &&
                      profile.position!.trim().isNotEmpty)
                    StatusChip(
                      label: profile.position!,
                      color: AppColors.royal600,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 10),
              _InfoRow(
                icon: Icons.badge_outlined,
                label: 'Position',
                value: profile.position ?? '—',
              ),
              _InfoRow(
                icon: Icons.apartment_outlined,
                label: 'Department',
                value: profile.department ?? '—',
              ),
              _InfoRow(
                icon: Icons.verified_user_outlined,
                label: 'Role',
                value: profile.isAdmin ? 'Administrator' : 'Employee',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Account', style: AppTypography.h3()),
              const SizedBox(height: 14),
              SecondaryButton(
                label: 'Change password',
                icon: Icons.lock_reset,
                onPressed: () => showDialog<bool>(
                  context: context,
                  builder: (context) => const _PasswordDialog(),
                ),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Sign out',
                icon: Icons.logout,
                background: AppColors.navy900,
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).signOut(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            '${AppConfig.appName} 1.0.0 · ${AppConfig.packageId}',
            style: AppTypography.caption(size: 11),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Future<void> _editPhoto() async {
    final profile = ref.read(currentProfileProvider);
    if (profile == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (profile.avatarPath != null &&
                profile.avatarPath!.isNotEmpty)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.danger,
                ),
                title: const Text(
                  'Remove photo',
                  style: TextStyle(color: AppColors.danger),
                ),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'remove') {
      await _removePhoto(profile);
      return;
    }
    final source = action == 'camera'
        ? ImageSource.camera
        : ImageSource.gallery;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      await _uploadPhoto(profile, picked);
    } catch (error) {
      _notify('Could not open the photo picker: ${_friendly(error)}');
    }
  }

  Future<void> _uploadPhoto(Profile profile, XFile file) async {
    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final media = _mediaType(file);
      final repository = ref.read(avatarRepositoryProvider);
      final path = await repository.upload(
        userId: profile.id,
        bytes: bytes,
        extension: media.extension,
        contentType: media.contentType,
      );
      await repository.setMyAvatar(path);
      final old = profile.avatarPath;
      if (old != null && old.isNotEmpty && old != path) {
        await repository.remove(old);
      }
      await ref.read(authControllerProvider.notifier).refreshProfile();
      ref.invalidate(avatarUrlProvider);
      _notify('Profile photo updated.');
    } catch (error) {
      _notify('Could not update photo: ${_friendly(error)}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removePhoto(Profile profile) async {
    final old = profile.avatarPath;
    if (old == null || old.isEmpty) return;
    setState(() => _uploading = true);
    try {
      final repository = ref.read(avatarRepositoryProvider);
      await repository.setMyAvatar(null);
      await repository.remove(old);
      await ref.read(authControllerProvider.notifier).refreshProfile();
      ref.invalidate(avatarUrlProvider);
      _notify('Profile photo removed.');
    } catch (error) {
      _notify('Could not remove photo: ${_friendly(error)}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  ({String extension, String contentType}) _mediaType(XFile file) {
    final mime = (file.mimeType ?? '').toLowerCase();
    final name = file.name.toLowerCase();
    if (mime.contains('png') || name.endsWith('.png')) {
      return (extension: 'png', contentType: 'image/png');
    }
    if (mime.contains('webp') || name.endsWith('.webp')) {
      return (extension: 'webp', contentType: 'image/webp');
    }
    return (extension: 'jpg', contentType: 'image/jpeg');
  }

  String _friendly(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _PhotoAvatar extends StatelessWidget {
  const _PhotoAvatar({
    required this.profile,
    required this.busy,
    this.onTap,
  });

  final Profile profile;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        EmployeeAvatar(profile: profile, size: 76, onTap: onTap),
        if (busy)
          const SizedBox(
            width: 76,
            height: 76,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: AppColors.royal600,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.canvas, width: 2),
            ),
            child: const Icon(
              Icons.photo_camera,
              size: 13,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppColors.muted),
          const SizedBox(width: 10),
          Text(
            label,
            style: AppTypography.body(size: 13, color: AppColors.muted),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.strong(size: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordDialog extends ConsumerStatefulWidget {
  const _PasswordDialog();

  @override
  ConsumerState<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends ConsumerState<_PasswordDialog> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 6) {
      setState(() => _error = 'Use at least 6 characters.');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).updatePassword(_password.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Password updated.')));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm password'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: AppTypography.body(size: 12, color: AppColors.danger),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _loading ? null : _save,
          child: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
