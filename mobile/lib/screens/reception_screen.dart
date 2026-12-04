import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/auto_refresh.dart';
import '../widgets/check_in_sheet.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/form_sheet.dart';
import '../widgets/section.dart';
import '../widgets/visit_card.dart';

/// Receptionist: check visitors in, register walk-ins, watch the waiting board.
class ReceptionScreen extends StatefulWidget {
  const ReceptionScreen({super.key});

  @override
  State<ReceptionScreen> createState() => _ReceptionScreenState();
}

class _ReceptionScreenState extends State<ReceptionScreen> with AutoRefresh {
  List<Visit> _board = [];
  List<Visit> _walkIns = [];
  List<Visit> _expected = [];
  List<User> _hosts = [];
  bool _loaded = false;
  String? _error;

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/reception');
      if (!mounted) return;
      setState(() {
        _board = visitsFrom(data['board']);
        _walkIns = visitsFrom(data['walk_ins']);
        _expected = visitsFrom(data['expected']);
        _hosts = usersFrom(data['hosts']);
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Sends a change to the API, then reloads the board.
  Future<void> _post(String path, [Map<String, dynamic>? body]) async {
    if (await runAction(context, Api.post(path, body)) != null) await refresh();
  }

  Future<void> _registerWalkIn() async {
    final form = <String, dynamic>{};
    final sent = await showFormSheet(
      context,
      title: 'Register a walk-in',
      subtitle: 'The host will be asked to approve the visit.',
      submitLabel: 'Send to host',
      fields: [
        textField(form, 'full_name', 'Full name', required: true, icon: Icons.person_outline),
        textField(form, 'company', 'Company', icon: Icons.business_outlined),
        textField(form, 'phone', 'Phone', required: true, icon: Icons.phone_outlined, keyboard: TextInputType.phone),
        textField(form, 'email', 'Email', icon: Icons.mail_outline, keyboard: TextInputType.emailAddress),
        dropdownField<int>(form, 'host_id', 'Host', {for (final h in _hosts) h.id: '${h.fullName} · ${h.department}'},
            icon: Icons.badge_outlined),
        textField(form, 'purpose', 'Purpose', required: true, icon: Icons.work_outline),
      ],
      onSubmit: () => Api.post('/reception/walkin', form),
    );
    if (sent == true) refresh();
  }

  List<Widget> _boardActions(Visit v) {
    if (v.isWithHost) {
      return [
        OutlinedButton(
          style: AppButtons.small,
          onPressed: () => _post('/reception/visits/${v.id}/checkout'),
          child: const Text('Check out'),
        ),
      ];
    }
    final escalation = v.escalation;
    return [
      if (escalation != null && !escalation.resolved)
        OutlinedButton(
          style: AppButtons.small,
          onPressed: () => _post('/reception/escalations/${escalation.id}/resolve'),
          child: const Text('Resolve'),
        ),
      FilledButton(
        style: AppButtons.smallSuccess,
        onPressed: () => _post('/reception/visits/${v.id}/met'),
        child: const Text('Host met'),
      ),
    ];
  }

  Widget? _walkInFooter(Visit v) => switch (v.status) {
        'PENDING_APPROVAL' => const Text('Waiting for the host…', style: TextStyle(color: AppColors.muted)),
        'APPROVED' => Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              style: AppButtons.small,
              onPressed: () => checkInPass(context, v.qrToken!, onCheckedIn: refresh),
              child: const Text('Check in'),
            ),
          ),
        'REJECTED' => Text(v.rejectionReason ?? 'Rejected', style: const TextStyle(color: AppColors.danger)),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    int count(String status) => _board.where((v) => v.status == status).length;

    return DashboardPage(
      title: 'Front desk',
      subtitle: 'Check visitors in and watch the waiting board.',
      loading: !_loaded,
      error: _error,
      onRefresh: refresh,
      stats: [
        StatItem(Icons.hourglass_top_rounded, 'Waiting for host', '${count('CHECKED_IN')}', AppColors.info),
        StatItem(Icons.warning_amber_rounded, 'Escalated', '${count('ESCALATED')}', AppColors.orange),
        StatItem(Icons.handshake_outlined, 'With host', '${count('WITH_HOST')}', AppColors.success),
        StatItem(Icons.event_outlined, 'Expected today', '${_expected.length}', AppColors.primary),
      ],
      floatingActionButton: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        FloatingActionButton.extended(
          heroTag: 'walk-in',
          onPressed: _registerWalkIn,
          backgroundColor: Colors.white,
          foregroundColor: AppColors.primary,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Walk-in'),
        ),
        const SizedBox(height: 12),
        FloatingActionButton.extended(
          heroTag: 'check-in',
          onPressed: () => showCheckInSheet(context, onCheckedIn: refresh),
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: const Text('Check in'),
        ),
      ]),
      children: [
        Section(
          title: 'Waiting board',
          icon: Icons.schedule_rounded,
          trailing: const Text('Live', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600)),
          emptyText: 'No visitors on site right now.',
          children: [for (final v in _board) VisitCard(visit: v, actions: _boardActions(v))],
        ),
        Section(
          title: 'Walk-in requests today',
          icon: Icons.directions_walk_rounded,
          emptyText: 'No walk-in requests today.',
          children: [
            for (final v in _walkIns)
              VisitRow(visit: v, subtitle: 'Host: ${v.host.fullName}', footer: _walkInFooter(v)),
          ],
        ),
        Section(
          title: 'Expected today',
          icon: Icons.event_outlined,
          emptyText: 'No more visitors expected today.',
          children: [
            for (final v in _expected)
              VisitRow(
                visit: v,
                subtitle: '${formatTime(v.expectedArrival)} · Host: ${v.host.fullName}',
                footer: v.status == 'APPROVED'
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          style: AppButtons.small,
                          onPressed: () => checkInPass(context, v.qrToken!, onCheckedIn: refresh),
                          child: const Text('Check in'),
                        ),
                      )
                    : const Text('Not registered yet', style: TextStyle(color: AppColors.muted)),
              ),
          ],
        ),
      ],
    );
  }
}
