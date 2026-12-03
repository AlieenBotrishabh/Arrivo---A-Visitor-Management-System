import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'auto_refresh.dart';
import 'section.dart';

/// Bell with an unread count. Tap to see notifications.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> with AutoRefresh, SingleTickerProviderStateMixin {
  late final _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  int _unread = 0;
  bool _loadedOnce = false;
  List<AppNotification> _items = [];

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/notifications');
      if (!mounted) return;
      final unread = data['unread'] as int;
      if (_loadedOnce && unread > _unread) _ring.forward(from: 0);
      setState(() {
        _unread = unread;
        _loadedOnce = true;
        _items = [for (final n in data['items']) AppNotification.fromJson(n)];
      });
    } on ApiException {
      // Try again on the next refresh.
    }
  }

  Future<void> _markAllRead() async {
    try {
      await Api.post('/notifications/read');
    } on ApiException {
      return;
    }
    await refresh();
  }

  void _open() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(children: [
              const Expanded(
                child: Text('Notifications', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              if (_unread > 0)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _markAllRead();
                  },
                  child: const Text('Mark all as read'),
                ),
            ]),
          ),
          const Divider(),
          Expanded(
            child: _items.isEmpty
                ? const EmptyState(text: 'No notifications yet.')
                : ListView.separated(
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(indent: 72),
                    itemBuilder: (context, i) => _NotificationTile(_items[i]),
                  ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      IconButton(
        tooltip: 'Notifications',
        onPressed: _open,
        // The bell swings when something new arrives.
        icon: AnimatedBuilder(
          animation: _ring,
          builder: (context, child) => Transform.rotate(
            angle: math.sin(_ring.value * math.pi * 8) * 0.35 * (1 - _ring.value),
            alignment: Alignment.topCenter,
            child: child,
          ),
          child: Icon(_unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
              color: Colors.white),
        ),
      ),
      Positioned(
        right: 4,
        top: 4,
        // The count pops in and out.
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
          child: _unread == 0
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(_unread),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    '$_unread',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
        ),
      ),
    ]);
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.notification);

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (notification.type) {
      'ARRIVAL' => (Icons.login_rounded, AppColors.info),
      'APPROVAL_REQUEST' => (Icons.how_to_reg_outlined, AppColors.warning),
      'ESCALATION' => (Icons.warning_amber_rounded, AppColors.orange),
      _ => (Icons.info_outline, AppColors.primary),
    };
    return ListTile(
      tileColor: notification.isRead ? null : const Color(0xFFF8F8FF),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        notification.message,
        style: TextStyle(fontWeight: notification.isRead ? FontWeight.w400 : FontWeight.w600),
      ),
      subtitle: Text('${formatTime(notification.createdAt)} · ${humanize(notification.type)}'),
    );
  }
}
