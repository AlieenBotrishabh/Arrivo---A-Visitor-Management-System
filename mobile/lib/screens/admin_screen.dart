import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/auth.dart';
import '../services/branding.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/form_sheet.dart';
import '../widgets/section.dart';
import 'reports_screen.dart';

/// Administrator: staff accounts, reports and settings (with the company logo), in three tabs.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [_StaffTab(), ReportsScreen(), _SettingsTab()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.group_outlined), selectedIcon: Icon(Icons.group), label: 'Staff'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune), label: 'Settings'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Staff

class _StaffTab extends StatefulWidget {
  const _StaffTab();

  @override
  State<_StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends State<_StaffTab> {
  List<User> _users = [];
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final users = usersFrom(await Api.get('/users'));
      if (!mounted) return;
      setState(() {
        _users = users;
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<User> get _employees => _users.where((u) => u.isHost && u.isActive).toList();

  Future<void> _addUser() async {
    final form = <String, dynamic>{'role': 'EMPLOYEE'};
    final added = await showFormSheet(
      context,
      title: 'Add user',
      submitLabel: 'Add user',
      fields: [
        textField(form, 'full_name', 'Full name', required: true, icon: Icons.person_outline),
        textField(form, 'email', 'Email', required: true, icon: Icons.mail_outline, keyboard: TextInputType.emailAddress),
        textField(form, 'password', 'First password', required: true, icon: Icons.lock_outline, password: true),
        textField(form, 'phone', 'Phone', icon: Icons.phone_outlined, keyboard: TextInputType.phone),
        textField(form, 'department', 'Department', icon: Icons.apartment_outlined),
        dropdownField<String>(form, 'role', 'Role', {
          'EMPLOYEE': 'Employee',
          'MANAGER': 'Manager',
          'RECEPTIONIST': 'Receptionist',
          'SECURITY': 'Security',
          'ADMIN': 'Admin',
        }, icon: Icons.badge_outlined),
        dropdownField<int?>(form, 'backup_user_id', 'Backup host', {
          null: 'None',
          for (final e in _employees) e.id: e.fullName,
        }, required: false, icon: Icons.support_agent_outlined),
      ],
      onSubmit: () => Api.post('/users', form),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _users.where((u) => u.isActive).length;
    return DashboardPage(
      title: 'Staff',
      subtitle: 'Accounts, roles and backup hosts.',
      loading: !_loaded,
      error: _error,
      onRefresh: _load,
      stats: [
        StatItem(Icons.group_outlined, 'Staff accounts', '${_users.length}', AppColors.primary),
        StatItem(Icons.verified_user_outlined, 'Active', '$active', AppColors.success),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addUser,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add user'),
      ),
      children: [
        Section(
          title: 'Staff',
          icon: Icons.group_outlined,
          children: [for (final u in _users) _UserTile(user: u, employees: _employees, onChanged: _load)],
        ),
      ],
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.employees, required this.onChanged});

  final User user;
  final List<User> employees;
  final VoidCallback onChanged;

  Future<void> _update(BuildContext context, Map<String, dynamic> changes) async {
    if (await runAction(context, Api.patch('/users/${user.id}', changes)) != null) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isMe = user.id == Auth.user?.id;

    return Opacity(
      opacity: user.isActive ? 1 : 0.55,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(children: [
          Row(children: [
            Avatar(name: user.fullName),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                Text(
                  '${humanize(user.role)} · ${user.email}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
              ]),
            ),
            // You can't disable your own account.
            Switch(
              value: user.isActive,
              onChanged: isMe ? null : (value) => _update(context, {'is_active': value}),
            ),
          ]),
          if (user.isHost)
            Padding(
              padding: const EdgeInsets.only(left: 52, top: 10, right: 8),
              child: DropdownButtonFormField<int?>(
                // Rebuild the field when the saved value changes.
                key: ValueKey('${user.id}-${user.backupUserId}'),
                initialValue: user.backupUserId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Backup host',
                  isDense: true,
                  prefixIcon: Icon(Icons.support_agent_outlined),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('None')),
                  for (final e in employees)
                    if (e.id != user.id) DropdownMenuItem(value: e.id, child: Text(e.fullName)),
                ],
                onChanged: (value) => _update(context, {'backup_user_id': value}),
              ),
            ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Settings

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _formKey = GlobalKey<FormState>();
  final _form = <String, dynamic>{};
  String? _logoUrl;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.get('/settings');
      if (!mounted) return;
      setState(() {
        _form
          ..['company_name'] = data['company_name']
          ..['ack_timeout_minutes'] = '${data['ack_timeout_minutes']}'
          ..['qr_valid_before_minutes'] = '${data['qr_valid_before_minutes']}';
        _logoUrl = data['logo_url'];
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await runAction(
      context,
      Api.put('/settings', {
        'company_name': _form['company_name'],
        'ack_timeout_minutes': int.parse(_form['ack_timeout_minutes']),
        'qr_valid_before_minutes': int.parse(_form['qr_valid_before_minutes']),
      }),
    );
  }

  /// Picks a PNG or JPEG from the gallery and uploads it as the company logo (max 512 KB).
  Future<void> _chooseLogo() async {
    final messenger = ScaffoldMessenger.of(context);
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, maxHeight: 400);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 512 * 1024) {
      showMessage(messenger, 'The logo must be under 512 KB.', error: true);
      return;
    }
    if (!mounted) return;
    if (await runAction(context, Api.put('/branding/logo', {'image': base64Encode(bytes)})) != null) _afterLogoChange();
  }

  Future<void> _removeLogo() async {
    if (await runAction(context, Api.delete('/branding/logo')) != null) _afterLogoChange();
  }

  Future<void> _afterLogoChange() async {
    await Branding.load(); // updates the logo everywhere in the app
    if (mounted) setState(() => _logoUrl = Branding.logoUrl.value);
  }

  String? _number(String? value) => int.tryParse(value ?? '') == null ? 'Enter a whole number' : null;

  Widget _numberField(String key, String label, IconData icon) => TextFormField(
        initialValue: _form[key],
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        onChanged: (value) => _form[key] = value.trim(),
        validator: _number,
      );

  @override
  Widget build(BuildContext context) {
    return DashboardPage(
      title: 'Settings',
      subtitle: 'Company logo, name and visit timers.',
      loading: !_loaded,
      error: _error,
      onRefresh: _load,
      children: [
        Section(
          title: 'Company logo',
          icon: Icons.image_outlined,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  height: 90,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.greySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _logoUrl == null
                      ? const Center(child: Text('No logo yet', style: TextStyle(color: AppColors.muted)))
                      : Image.network(Api.link(_logoUrl!), fit: BoxFit.contain),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Shown in the app, on the website, the visitor pass and PDF reports. PNG or JPEG, up to 512 KB.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _chooseLogo,
                      icon: const Icon(Icons.upload_rounded, size: 18),
                      label: Text(_logoUrl == null ? 'Upload logo' : 'Change logo'),
                    ),
                  ),
                  if (_logoUrl != null) ...[
                    const SizedBox(width: 10),
                    OutlinedButton(style: AppButtons.danger, onPressed: _removeLogo, child: const Text('Remove')),
                  ],
                ]),
              ]),
            ),
          ],
        ),
        Section(
          title: 'Settings',
          icon: Icons.tune_rounded,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  textField(_form, 'company_name', 'Company name', required: true, icon: Icons.apartment_outlined),
                  const SizedBox(height: 14),
                  _numberField('ack_timeout_minutes', 'Host reply timeout (minutes)', Icons.timer_outlined),
                  const SizedBox(height: 14),
                  _numberField('qr_valid_before_minutes', 'QR valid from (minutes before visit)', Icons.qr_code_2),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: _save, child: const Text('Save settings')),
                ]),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
