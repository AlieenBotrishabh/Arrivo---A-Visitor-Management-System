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

class _NotificationBellState extends State<NotificationBell> with AutoRefresh {
  int _unread = 0;
  List<AppNotification> _items = [];

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/notifications');
      if (!mounted) return;
      setState(() {
        _unread = data['unread'];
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
        icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
      ),
      if (_unread > 0)
        Positioned(
          right: 4,
          top: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(99)),
            child: Text(
              '$_unread',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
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
