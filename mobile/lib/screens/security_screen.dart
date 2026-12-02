import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/auto_refresh.dart';
import '../widgets/check_in_sheet.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/section.dart';
import '../widgets/visit_card.dart';

/// Security guard: scan passes at the gate; everything else is view-only.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> with AutoRefresh {
  List<Visit> _onSite = [];
  List<Visit> _expected = [];
  bool _loaded = false;
  String? _error;

  @override
  Future<void> refresh() async {
    try {
      final data = await Api.get('/security');
      if (!mounted) return;
      setState(() {
        _onSite = visitsFrom(data['board']);
        _expected = visitsFrom(data['expected']);
        _loaded = true;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DashboardPage(
      title: 'Security gate',
      subtitle: 'Verify passes and see who is on site.',
      loading: !_loaded,
      error: _error,
      onRefresh: refresh,
      stats: [
        StatItem(Icons.people_alt_outlined, 'Visitors on site', '${_onSite.length}', AppColors.success),
        StatItem(Icons.event_outlined, 'Expected today', '${_expected.length}', AppColors.primary),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCheckInSheet(context, onCheckedIn: refresh),
        icon: const Icon(Icons.qr_code_scanner_rounded),
        label: const Text('Scan pass'),
      ),
      children: [
        Section(
          title: 'Visitors on site',
          icon: Icons.people_alt_outlined,
          emptyText: 'No visitors on site right now.',
          children: [for (final v in _onSite) VisitCard(visit: v)],
        ),
        Section(
          title: 'Expected today',
          icon: Icons.event_outlined,
          emptyText: 'No more visitors expected today.',
          children: [
            for (final v in _expected)
              VisitRow(visit: v, subtitle: '${formatTime(v.expectedArrival)} · Host: ${v.host.fullName}'),
          ],
        ),
      ],
    );
  }
}
