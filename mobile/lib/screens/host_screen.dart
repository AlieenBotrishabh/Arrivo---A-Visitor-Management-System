import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../services/api.dart';
import '../services/auth.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/auto_refresh.dart';
import '../widgets/avatar.dart';
import '../widgets/countdown.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/form_sheet.dart';
import '../widgets/motion.dart';
import '../widgets/section.dart';
import '../widgets/status_badge.dart';
import '../widgets/visit_card.dart';
import 'portal/pass_screen.dart';

/// Employee (host): arrival alerts, walk-in approvals, invitations and my visits.
class HostScreen extends StatefulWidget {
  const HostScreen({super.key});

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> with AutoRefresh {
  List<Visit> _alerts = [];
  List<Visit> _approvals = [];
  List<Visit> _visits = [];
  List<User> _colleagues = [];
  bool _loaded = false;
  String? _error;

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/host');
      if (!mounted) return;
      setState(() {
        _alerts = visitsFrom(data['alerts']);
        _approvals = visitsFrom(data['approvals']);
        _visits = visitsFrom(data['visits']);
        _colleagues = usersFrom(data['colleagues']);
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _invite() async {
    final form = <String, dynamic>{};
    final sent = await showFormSheet(
      context,
      title: 'Invite a visitor',
      subtitle: "They'll get a link to register and receive a QR pass.",
      submitLabel: 'Send invitation',
      fields: [
        textField(form, 'invite_email', 'Visitor email',
            required: true, icon: Icons.mail_outline, keyboard: TextInputType.emailAddress),
        textField(form, 'purpose', 'Purpose', required: true, icon: Icons.work_outline),
        dateTimeField(form, 'expected_arrival', 'Date and time'),
        textField(form, 'meeting_room', 'Meeting room', icon: Icons.meeting_room_outlined),
      ],
      onSubmit: () => Api.post('/host/invite', form),
    );
    if (sent == true) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final me = Auth.user!;
    final upcoming = _visits.where((v) => v.status == 'INVITED' || v.status == 'APPROVED').length;

    return DashboardPage(
      title: '${greeting()}, ${me.firstName}',
      subtitle: 'Your visitors, invitations and approvals.',
      loading: !_loaded,
      error: _error,
      onRefresh: refresh,
      stats: [
        StatItem(Icons.notifications_active_outlined, 'Waiting for you', '${_alerts.length}', AppColors.orange),
        StatItem(Icons.how_to_reg_outlined, 'Walk-ins to approve', '${_approvals.length}', AppColors.warning),
        StatItem(Icons.event_outlined, 'Upcoming visits', '$upcoming', AppColors.primary),
        StatItem(Icons.people_outline, 'All my visits', '${_visits.length}', AppColors.info),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _invite,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Invite'),
      ),
      children: [
        if (_alerts.isNotEmpty)
          Section(
            title: 'Visitors waiting at reception',
            icon: Icons.notifications_active_outlined,
            children: [
              for (final v in _alerts) _AlertTile(visit: v, me: me, colleagues: _colleagues, onChanged: refresh),
            ],
          ),
        if (_approvals.isNotEmpty)
          Section(
            title: 'Walk-ins waiting for approval',
            icon: Icons.directions_walk_rounded,
            children: [for (final v in _approvals) _ApprovalTile(visit: v, onChanged: refresh)],
          ),
        Section(
          title: 'My visits',
          icon: Icons.event_note_outlined,
          emptyText: 'No visits yet. Tap Invite to add one.',
          children: [for (final v in _visits) _MyVisitTile(visit: v, onChanged: refresh)],
        ),
      ],
    );
  }
}

/// A visitor who checked in and is waiting for me (or for me as backup host).
class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.visit, required this.me, required this.colleagues, required this.onChanged});

  final Visit visit;
  final User me;
  final List<User> colleagues;
  final VoidCallback onChanged;

  String get _actionPath => '/host/visits/${visit.id}/action';

  Future<void> _post(BuildContext context, String path, [Map<String, dynamic>? body]) async {
    if (await runAction(context, Api.post(path, body)) != null) onChanged();
  }

  Future<void> _sheet(BuildContext context, String title, String button, Widget field, Map<String, dynamic> body) async {
    final done = await showFormSheet(
      context,
      title: title,
      submitLabel: button,
      fields: [field],
      onSubmit: () => Api.post(_actionPath, body),
    );
    if (done == true) onChanged();
  }

  void _sendToRoom(BuildContext context) {
    final form = <String, dynamic>{'action': 'SEND_TO_ROOM', 'room': visit.meetingRoom ?? ''};
    _sheet(context, 'Send to meeting room', 'Send',
        textField(form, 'room', 'Room', required: true, icon: Icons.meeting_room_outlined), form);
  }

  void _delegate(BuildContext context) {
    final form = <String, dynamic>{'action': 'DELEGATE'};
    _sheet(
      context,
      'Delegate to a colleague',
      'Delegate',
      dropdownField<int>(form, 'delegate_to_id', 'Colleague', {for (final c in colleagues) c.id: c.fullName},
          icon: Icons.person_outline),
      form,
    );
  }

  void _reschedule(BuildContext context) {
    final form = <String, dynamic>{'action': 'RESCHEDULE'};
    _sheet(context, 'Reschedule the visit', 'Reschedule', dateTimeField(form, 'new_time', 'New date and time'), form);
  }

  @override
  Widget build(BuildContext context) {
    final replied = visit.acknowledgedAt != null;

    return CountdownBuilder(
      deadline: replied ? null : visit.ackDeadline,
      builder: (context, secondsLeft) {
        final overdue = visit.status == 'ESCALATED' || (!replied && secondsLeft <= 0);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          color: overdue ? AppColors.orangeSoft : Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Avatar(name: visit.visitorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(visit.visitorName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  Text(
                    '${visit.purpose} · arrived ${formatTime(visit.arrivedAt)}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                  ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                StatusBadge(visit.status),
                if (!replied) ...[
                  const SizedBox(height: 6),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(
                      secondsLeft > 0 ? '${formatCountdown(secondsLeft)} to reply' : 'Time is up',
                      style: TextStyle(fontWeight: FontWeight.w700, color: overdue ? AppColors.orange : AppColors.text),
                    ),
                    const SizedBox(width: 8),
                    CountdownRing(secondsLeft: secondsLeft, totalSeconds: replySeconds(visit), size: 20),
                  ]),
                ],
              ]),
            ]),
            if (visit.hostId != me.id) ...[
              const SizedBox(height: 8),
              Text(
                'You are the backup for ${visit.host.fullName}',
                style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 12),
            if (replied)
              Row(children: [
                const Icon(Icons.check_circle, color: AppColors.success, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(visit.hostNote ?? 'You replied')),
                FilledButton(
                  style: AppButtons.smallSuccess,
                  onPressed: () => _post(context, '/reception/visits/${visit.id}/met'),
                  child: const Text('I met the visitor'),
                ),
              ])
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  style: AppButtons.smallSuccess,
                  onPressed: () => _post(context, _actionPath, {'action': 'COMING_NOW'}),
                  icon: const Icon(Icons.directions_walk_rounded, size: 18),
                  label: const Text('Coming now'),
                ),
                OutlinedButton.icon(
                  style: AppButtons.small,
                  onPressed: () => _sendToRoom(context),
                  icon: const Icon(Icons.meeting_room_outlined, size: 18),
                  label: const Text('Meeting room'),
                ),
                OutlinedButton.icon(
                  style: AppButtons.small,
                  onPressed: () => _delegate(context),
                  icon: const Icon(Icons.people_outline, size: 18),
                  label: const Text('Delegate'),
                ),
                OutlinedButton.icon(
                  style: AppButtons.small,
                  onPressed: () => _reschedule(context),
                  icon: const Icon(Icons.event_repeat_outlined, size: 18),
                  label: const Text('Reschedule'),
                ),
              ]),
          ]),
        );
      },
    );
  }
}

/// A walk-in asking to see me: approve or reject.
class _ApprovalTile extends StatelessWidget {
  const _ApprovalTile({required this.visit, required this.onChanged});

  final Visit visit;
  final VoidCallback onChanged;

  Future<void> _approve(BuildContext context) async {
    if (await runAction(context, Api.post('/host/visits/${visit.id}/approve')) != null) onChanged();
  }

  Future<void> _reject(BuildContext context) async {
    final form = <String, dynamic>{};
    final done = await showFormSheet(
      context,
      title: 'Reject ${visit.visitorName}?',
      subtitle: 'Reception will see your reason.',
      submitLabel: 'Reject',
      fields: [textField(form, 'reason', 'Reason', icon: Icons.notes_outlined)],
      onSubmit: () => Api.post('/host/visits/${visit.id}/reject', {'reason': form['reason'] ?? ''}),
    );
    if (done == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return VisitRow(
      visit: visit,
      subtitle: [
        if (visit.visitorCompany.isNotEmpty) visit.visitorCompany,
        visit.purpose,
        'since ${formatTime(visit.expectedArrival)}',
      ].join(' · '),
      footer: Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            style: AppButtons.danger,
            onPressed: () => _reject(context),
            icon: const Icon(Icons.close_rounded),
            label: const Text('Reject'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            style: AppButtons.success,
            onPressed: () => _approve(context),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Approve'),
          ),
        ),
      ]),
    );
  }
}

/// One of my visits, with the action that fits its status.
class _MyVisitTile extends StatelessWidget {
  const _MyVisitTile({required this.visit, required this.onChanged});

  final Visit visit;
  final VoidCallback onChanged;

  Widget? _footer(BuildContext context) {
    switch (visit.status) {
      case 'INVITED':
        // Emails aren't sent in the demo, so the host shares the link.
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '$webUrl/portal/${visit.inviteToken}'));
              showMessage(ScaffoldMessenger.of(context), 'Invitation link copied.');
            },
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text('Copy invitation link'),
          ),
        );
      case 'APPROVED':
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => PassScreen(qrToken: visit.qrToken!)),
            ),
            icon: const Icon(Icons.qr_code_2_rounded, size: 18),
            label: const Text('View visitor pass'),
          ),
        );
      case 'WITH_HOST':
        return Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            style: AppButtons.small,
            onPressed: () async {
              final result = await runAction(context, Api.post('/reception/visits/${visit.id}/checkout'));
              if (result != null) onChanged();
            },
            child: const Text('Check out'),
          ),
        );
      case 'REJECTED':
        return Text(visit.rejectionReason ?? '', style: const TextStyle(color: AppColors.danger));
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return VisitRow(
      visit: visit,
      subtitle: [
        visit.purpose,
        if (visit.meetingRoom != null) visit.meetingRoom!,
        formatDateTime(visit.expectedArrival),
      ].join(' · '),
      footer: _footer(context),
    );
  }
}
