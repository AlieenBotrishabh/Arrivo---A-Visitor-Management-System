import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/auto_refresh.dart';
import '../widgets/avatar.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/section.dart';
import '../widgets/visit_card.dart';
import 'host_screen.dart';
import 'reports_screen.dart';

/// Manager: hosts their own visitors, watches the team's visitors and runs reports.
class ManagerScreen extends StatefulWidget {
  const ManagerScreen({super.key});

  @override
  State<ManagerScreen> createState() => _ManagerScreenState();
}

class _ManagerScreenState extends State<ManagerScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [HostScreen(), TeamScreen(), ReportsScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'My visits'),
          NavigationDestination(
              icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'My team'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Reports'),
        ],
      ),
    );
  }
}

/// Today's visitors for everyone in the manager's department (GET /api/manager/team).
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> with AutoRefresh {
  Map<String, dynamic>? _data;
  String? _error;

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/manager/team');
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final onSite = data == null ? <Visit>[] : visitsFrom(data['on_site']);
    final today = data == null ? <Visit>[] : visitsFrom(data['today']);
    final members = data == null ? const [] : data['members'] as List;
    final department = data?['department'] as String? ?? '';

    return DashboardPage(
      title: 'My team',
      subtitle: "Today's visitors for ${department.isEmpty ? 'your team' : department}.",
      loading: data == null,
      error: _error,
      onRefresh: refresh,
      stats: [
        StatItem(Icons.groups_outlined, 'Team members', '${members.length}', AppColors.primary),
        StatItem(Icons.event_outlined, 'Visitors today', '${today.length}', AppColors.info),
        StatItem(Icons.place_outlined, 'On site now', '${onSite.length}', AppColors.success),
        StatItem(Icons.hourglass_top_rounded, 'Waiting approval', '${(data?['pending'] as List?)?.length ?? 0}',
            AppColors.orange),
      ],
      children: [
        Section(
          title: 'On site now',
          icon: Icons.place_outlined,
          emptyText: 'No team visitors on site right now.',
          children: [for (final v in onSite) VisitCard(visit: v)],
        ),
        Section(
          title: "Today's visits",
          icon: Icons.event_outlined,
          emptyText: 'No visitors for the team today.',
          children: [
            for (final v in today)
              VisitRow(visit: v, subtitle: '${formatTime(v.expectedArrival)} · Host: ${v.host.fullName}'),
          ],
        ),
        Section(
          title: 'Team',
          icon: Icons.groups_outlined,
          children: [
            for (final m in members)
              ListTile(
                leading: Avatar(name: m['full_name']),
                title: Text(m['full_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(humanize(m['role'])),
                trailing: Text('${m['visits_today']} today',
                    style: TextStyle(
                      color: m['visits_today'] > 0 ? AppColors.success : AppColors.muted,
                      fontWeight: FontWeight.w600,
                    )),
              ),
          ],
        ),
      ],
    );
  }
}
