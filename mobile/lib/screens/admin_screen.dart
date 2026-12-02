import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../services/auth.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/form_sheet.dart';
import '../widgets/section.dart';
import '../widgets/visit_card.dart';

/// Administrator: staff accounts, reports and settings, in three tabs.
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
      body: IndexedStack(index: _tab, children: const [_StaffTab(), _ReportsTab(), _SettingsTab()]),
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

  List<User> get _employees => _users.where((u) => u.role == 'EMPLOYEE' && u.isActive).toList();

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
          if (user.role == 'EMPLOYEE')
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

// ---------------------------------------------------------------- Reports

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  List<Visit> _visits = [];
  List<dynamic> _perHost = [];
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.get('/reports');
      if (!mounted) return;
      setState(() {
        _visits = visitsFrom(data['visits']);
        _perHost = data['per_host'];
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final waits = _visits.map((v) => v.waitSeconds).whereType<int>().toList();
    final averageWait = waits.isEmpty ? null : (waits.reduce((a, b) => a + b) / waits.length).round();

    return DashboardPage(
      title: 'Reports',
      subtitle: 'Waiting time and meeting time, measured separately.',
      loading: !_loaded,
      error: _error,
      onRefresh: _load,
      stats: [
        StatItem(Icons.event_note_outlined, 'Total visits', '${_visits.length}', AppColors.primary),
        StatItem(Icons.timer_outlined, 'Average wait', formatMinutes(averageWait), AppColors.info),
        StatItem(Icons.warning_amber_rounded, 'Escalations', '${_visits.where((v) => v.escalation != null).length}',
            AppColors.orange),
        StatItem(Icons.task_alt_rounded, 'Completed', '${_visits.where((v) => v.status == 'CHECKED_OUT').length}',
            AppColors.success),
      ],
      children: [
        Section(
          title: 'Waiting time per host',
          icon: Icons.bar_chart_rounded,
          children: [
            for (final row in _perHost)
              ListTile(
                leading: Avatar(name: row['host']['full_name']),
                title: Text(row['host']['full_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${row['visits']} visits · average wait '
                  '${formatMinutes((row['avg_wait_seconds'] as num?)?.round())}',
                ),
                trailing: row['escalated'] > 0
                    ? Chip(
                        label: Text('${row['escalated']} escalated'),
                        backgroundColor: AppColors.orangeSoft,
                        side: BorderSide.none,
                        labelStyle: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600),
                      )
                    : null,
              ),
          ],
        ),
        Section(
          title: 'All visits',
          icon: Icons.event_note_outlined,
          children: [
            for (final v in _visits)
              VisitRow(
                visit: v,
                subtitle: '${v.host.fullName} · ${formatDateTime(v.expectedArrival)}',
                footer: v.arrivedAt == null
                    ? null
                    : Text(
                        'Waited ${formatMinutes(v.waitSeconds)} · Meeting ${formatMinutes(v.meetingSeconds)}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
              ),
          ],
        ),
      ],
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
      subtitle: 'Company name and visit timers.',
      loading: !_loaded,
      error: _error,
      onRefresh: _load,
      children: [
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
