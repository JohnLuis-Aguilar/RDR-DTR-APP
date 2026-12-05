import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/app_settings.dart';
import '../../data/providers.dart';
import 'admin_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return settings.when(
      loading: () =>
          const Center(child: LoadingView(message: 'Loading settings')),
      error: (error, _) => AdminErrorView(
        error: error,
        onRetry: () => ref.invalidate(settingsProvider),
      ),
      data: (value) => _SettingsForm(initial: value),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.initial});

  final AppSettings initial;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  late final TextEditingController _company;
  late final TextEditingController _grace;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late String _cutOff;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _company = TextEditingController(text: widget.initial.companyName);
    _grace = TextEditingController(text: '${widget.initial.graceMinutes}');
    _start = widget.initial.workStart;
    _end = widget.initial.workEnd;
    _cutOff = widget.initial.cutOffType;
  }

  @override
  void dispose() {
    _company.dispose();
    _grace.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (picked != null && mounted) {
      setState(() {
        if (start) {
          _start = picked;
        } else {
          _end = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    final company = _company.text.trim();
    if (company.isEmpty) {
      setState(() => _error = 'Company name is required.');
      return;
    }
    final grace = int.tryParse(_grace.text.trim());
    if (grace == null || grace < 0 || grace > 240) {
      setState(
        () => _error = 'Grace period must be between 0 and 240 minutes.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final updated = AppSettings(
      companyName: company,
      timezone: widget.initial.timezone,
      workStart: _start,
      workEnd: _end,
      graceMinutes: grace,
      cutOffType: _cutOff,
    );
    try {
      await ref.read(settingsRepositoryProvider).save(updated);
      ref.invalidate(settingsProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Settings saved.')));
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
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const PageHeader(
          title: 'Settings',
          subtitle: 'Company profile and attendance rules',
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionHeader(
                title: 'Company',
                subtitle: 'Shown across the app and exports',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _company,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Company name'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionHeader(
                title: 'Work schedule',
                subtitle: 'Used to mark late clock-ins',
              ),
              const SizedBox(height: 16),
              _TimeField(
                label: 'Work start',
                value: _start,
                onTap: () => _pick(true),
              ),
              const SizedBox(height: 12),
              _TimeField(
                label: 'Work end',
                value: _end,
                onTap: () => _pick(false),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _grace,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Grace period (minutes)',
                  helperText: 'Clock-ins after start + grace are marked late.',
                ),
              ),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Time zone'),
                child: Text(
                  '${widget.initial.timezone} (GMT+8)',
                  style: AppTypography.body(size: 14),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SectionHeader(
                title: 'Payroll cut-off',
                subtitle: 'Semi-monthly period',
              ),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Cut-off schedule',
                ),
                child: Text(
                  '1–15 and 16–end of month',
                  style: AppTypography.body(size: 14),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Cut-off type is fixed to semi-monthly in this version.',
                style: AppTypography.caption(size: 12),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.danger.withValues(alpha: 0.25),
              ),
            ),
            child: Text(
              _error!,
              style: AppTypography.body(size: 13, color: AppColors.danger),
            ),
          ),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          label: 'Save settings',
          icon: Icons.save_outlined,
          loading: _busy,
          onPressed: _save,
        ),
        const SizedBox(height: 22),
        Text(
          'RDR DTR · Version 1.0.0',
          textAlign: TextAlign.center,
          style: AppTypography.caption(size: 11),
        ),
      ],
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final TimeOfDay value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.schedule, size: 18),
        ),
        child: Text(value.format(context), style: AppTypography.body(size: 14)),
      ),
    );
  }
}
