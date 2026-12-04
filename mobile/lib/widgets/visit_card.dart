import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'avatar.dart';
import 'countdown.dart';
import 'motion.dart';
import 'status_badge.dart';

/// A visitor on site, with the host-reply countdown.
/// The card turns orange when the time is up (design PDF, section 4.4).
class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit, this.actions = const []});

  final Visit visit;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return CountdownBuilder(
      deadline: visit.waitingForReply ? visit.ackDeadline : null,
      builder: (context, secondsLeft) {
        final overdue = visit.status == 'ESCALATED' || (visit.waitingForReply && secondsLeft <= 0);
        final escalation = visit.escalation;

        // Fades to orange when the host's time runs out.
        return AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          color: overdue ? AppColors.orangeSoft : Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _VisitorLine(
              visit: visit,
              subtitle: [
                if (visit.visitorCompany.isNotEmpty) visit.visitorCompany,
                'Host: ${visit.host.fullName}',
              ].join(' · '),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.login_rounded, size: 15, color: AppColors.muted),
              const SizedBox(width: 6),
              Text('Arrived ${formatTime(visit.arrivedAt)}', style: const TextStyle(color: AppColors.muted)),
              const SizedBox(width: 12),
              Expanded(child: Align(alignment: Alignment.centerRight, child: _state(secondsLeft))),
            ]),
            if (escalation != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.phone_in_talk_outlined, size: 16, color: AppColors.orange),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Call ${escalation.contact}${escalation.resolved ? ' · resolved' : ''}',
                    style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: actions),
            ],
          ]),
        );
      },
    );
  }

  /// Timer, host's reply, or time with host.
  Widget _state(int secondsLeft) {
    if (visit.isWithHost) {
      return Text('Waited ${formatMinutes(visit.waitSeconds)}', style: const TextStyle(color: AppColors.success));
    }
    if (visit.acknowledgedAt != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle, size: 16, color: AppColors.success),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            visit.hostNote ?? 'Host replied',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ]);
    }
    final overdue = secondsLeft <= 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(
        overdue ? 'No reply from host' : '${formatCountdown(secondsLeft)} left',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: overdue ? AppColors.orange : AppColors.text,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(width: 8),
      CountdownRing(secondsLeft: secondsLeft, totalSeconds: replySeconds(visit), size: 22),
    ]);
  }
}

/// How long the host had to reply (normally 5 minutes).
int replySeconds(Visit visit) {
  final arrived = visit.arrivedAt;
  final deadline = visit.ackDeadline;
  if (arrived == null || deadline == null) return 300;
  return deadline.difference(arrived).inSeconds.clamp(1, 3600);
}

/// A simple visit row: avatar, name, a subtitle and the status.
class VisitRow extends StatelessWidget {
  const VisitRow({super.key, required this.visit, required this.subtitle, this.footer});

  final Visit visit;
  final String subtitle;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _VisitorLine(visit: visit, subtitle: subtitle),
        if (footer != null) Padding(padding: const EdgeInsets.only(left: 52, top: 10), child: footer),
      ]),
    );
  }
}

class _VisitorLine extends StatelessWidget {
  const _VisitorLine({required this.visit, required this.subtitle});

  final Visit visit;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final verification = visit.verification;
    return Row(children: [
      VisitorPhoto(name: visit.visitorName, photoUrl: verification?.photoUrl),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            visit.visitorName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          if (verification != null) ...[
            const SizedBox(height: 4),
            IdChip(label: verification.idLabel, number: verification.idNumber),
          ],
        ]),
      ),
      const SizedBox(width: 8),
      StatusBadge(visit.status),
    ]);
  }
}
