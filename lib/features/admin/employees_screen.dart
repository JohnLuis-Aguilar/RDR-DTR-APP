import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/profile.dart';
import '../../data/providers.dart';
import 'admin_widgets.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(employeesProvider);
        try {
          await ref.read(employeesProvider.future);
        } catch (_) {}
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'Employees',
            subtitle: 'Accounts, roles, and access',
            actions: [
              PrimaryButton(
                label: 'Add employee',
                icon: Icons.person_add_alt_1,
                expand: false,
                height: 42,
                onPressed: () => _openForm(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search by name or employee ID',
              prefixIcon: Icon(Icons.search, size: 18),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 14),
          employees.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: LoadingView(message: 'Loading employees'),
            ),
            error: (error, _) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Could not load employees',
                    style: AppTypography.strong(size: 15),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    error.toString().replaceFirst('Exception: ', ''),
                    style: AppTypography.body(size: 13, color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Try again',
                    icon: Icons.refresh,
                    expand: false,
                    onPressed: () => ref.invalidate(employeesProvider),
                  ),
                ],
              ),
            ),
            data: (list) {
              final filtered = list.where((profile) {
                if (_query.isEmpty) return true;
                return profile.fullName.toLowerCase().contains(_query) ||
                    profile.employeeCode.toLowerCase().contains(_query);
              }).toList();
              if (filtered.isEmpty) {
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    title: _query.isEmpty
                        ? 'No employees yet'
                        : 'No matching employees',
                    message: _query.isEmpty
                        ? 'Create the first employee account to get started.'
                        : 'Try a different name or employee ID.',
                    icon: Icons.people_outline,
                  ),
                );
              }
              return Column(
                children: [
                  for (final profile in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _EmployeeRow(
                        profile: profile,
                        onEdit: () => _openForm(profile: profile),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openForm({Profile? profile}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _EmployeeFormDialog(profile: profile),
    );
    if (!mounted || saved != true) return;
    ref.invalidate(employeesProvider);
    ref.invalidate(dashboardProvider);
  }
}

class _EmployeeRow extends ConsumerWidget {
  const _EmployeeRow({required this.profile, required this.onEdit});

  final Profile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelf = ref.watch(currentProfileProvider)?.id == profile.id;
    final subtitle = [
      profile.employeeCode,
      profile.position,
      profile.department,
    ].where((value) => value != null && value.isNotEmpty).join(' · ');
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EmployeeAvatar(profile: profile, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  profile.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.strong(size: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle.isEmpty ? 'No position set' : subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption(size: 12),
                ),
                if (profile.email != null && profile.email!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    profile.email!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption(size: 11),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    profile.role == 'admin'
                        ? StatusChip.admin
                        : StatusChip.employee,
                    if (!profile.isActive) StatusChip.inactive,
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz, size: 20),
            tooltip: 'Employee actions',
            onSelected: (value) => _handleAction(context, ref, value, isSelf),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(
                value: 'password',
                child: Text('Set temporary password'),
              ),
              if (!isSelf)
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(profile.isActive ? 'Deactivate' : 'Activate'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    String action,
    bool isSelf,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    if (isSelf && action == 'toggle') {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('You cannot deactivate your own account.'),
        ),
      );
      return;
    }
    if (action == 'edit') {
      onEdit();
      return;
    }
    if (action == 'password') {
      final updated = await showDialog<bool>(
        context: context,
        builder: (context) => _PasswordDialog(profile: profile),
      );
      if (updated == true) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Temporary password updated for ${profile.fullName}.',
            ),
          ),
        );
      }
      return;
    }
    if (action == 'toggle') {
      if (profile.isActive) {
        final confirmed = await _confirm(
          context,
          title: 'Deactivate employee?',
          message: '${profile.fullName} will no longer be able to sign in.',
          confirmLabel: 'Deactivate',
        );
        if (confirmed != true) return;
      }
      try {
        await ref
            .read(adminRepositoryProvider)
            .setActive(id: profile.id, active: !profile.isActive);
        ref.invalidate(employeesProvider);
        ref.invalidate(dashboardProvider);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              profile.isActive
                  ? 'Employee deactivated.'
                  : 'Employee activated.',
            ),
          ),
        );
      } catch (error) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not update employee: $error')),
        );
      }
    }
  }
}

class _EmployeeFormDialog extends ConsumerStatefulWidget {
  const _EmployeeFormDialog({this.profile});

  final Profile? profile;

  @override
  ConsumerState<_EmployeeFormDialog> createState() =>
      _EmployeeFormDialogState();
}

class _EmployeeFormDialogState extends ConsumerState<_EmployeeFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.profile?.email ?? '');
  final _password = TextEditingController();
  late final _fullName = TextEditingController(
    text: widget.profile?.fullName ?? '',
  );
  late final _employeeCode = TextEditingController(
    text: widget.profile?.employeeCode ?? '',
  );
  late final _position = TextEditingController(
    text: widget.profile?.position ?? '',
  );
  late final _department = TextEditingController(
    text: widget.profile?.department ?? '',
  );
  late String _role = widget.profile?.role ?? 'employee';
  bool _busy = false;
  String? _error;

  bool get _isEdit => widget.profile != null;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _fullName.dispose();
    _employeeCode.dispose();
    _position.dispose();
    _department.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Edit employee' : 'Add employee'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isEdit) ...[
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      if (email.isEmpty) return 'Email is required';
                      final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(email);
                      if (!valid) return 'Enter a valid email';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Temporary password',
                      helperText: 'At least 6 characters',
                    ),
                    validator: (value) {
                      if ((value ?? '').length < 6) {
                        return 'Use at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _fullName,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Full name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _employeeCode,
                  decoration: const InputDecoration(labelText: 'Employee ID'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Employee ID is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _position,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Position (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _department,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Department (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(
                      value: 'employee',
                      child: Text('Employee'),
                    ),
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text('Administrator'),
                    ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _role = value);
                          }
                        },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: AppTypography.body(
                      size: 13,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isEdit ? 'Save changes' : 'Create account'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    if (_isEdit) {
      final current = ref.read(currentProfileProvider);
      if (current?.id == widget.profile!.id && _role != widget.profile!.role) {
        setState(() {
          _busy = false;
          _error = 'You cannot change your own role.';
        });
        return;
      }
    }
    final position = _position.text.trim();
    final department = _department.text.trim();
    try {
      final repository = ref.read(adminRepositoryProvider);
      if (_isEdit) {
        await repository.updateEmployee(
          id: widget.profile!.id,
          fullName: _fullName.text,
          employeeCode: _employeeCode.text,
          position: position.isEmpty ? null : position,
          department: department.isEmpty ? null : department,
          role: _role,
        );
      } else {
        await repository.createEmployee(
          email: _email.text,
          password: _password.text,
          fullName: _fullName.text,
          employeeCode: _employeeCode.text,
          position: position.isEmpty ? null : position,
          department: department.isEmpty ? null : department,
          role: _role,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }
}

class _PasswordDialog extends ConsumerStatefulWidget {
  const _PasswordDialog({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends ConsumerState<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminRepositoryProvider)
          .setTemporaryPassword(
            userId: widget.profile.id,
            password: _password.text,
          );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set temporary password'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Set a temporary password for ${widget.profile.fullName}. '
                'They can change it after signing in.',
                style: AppTypography.body(size: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'New password',
                  helperText: 'At least 6 characters',
                ),
                validator: (value) => (value ?? '').length < 6
                    ? 'Use at least 6 characters'
                    : null,
                onFieldSubmitted: (_) {
                  if (!_busy) _submit();
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: AppTypography.body(size: 13, color: AppColors.danger),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Update password'),
        ),
      ],
    );
  }
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
