import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/dashboard_page.dart';
import '../widgets/section.dart';
import '../widgets/visit_card.dart';

/// Report generator (GET /api/reports): admins see every visit, managers their department.
/// Pick a date range and host, then share the report as CSV or PDF.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

/// Quick date ranges: label -> days back from today.
const _presets = {'Today': 0, '7 days': 6, '30 days': 29};

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _start = _today().subtract(const Duration(days: 6));
  DateTime _end = _today();
  int? _hostId;
  Map<String, dynamic>? _data;
  String? _error;
  bool _sharing = false;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String get _query =>
      'start=${toApiDay(_start)}&end=${toApiDay(_end)}${_hostId == null ? '' : '&host_id=$_hostId'}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.get('/reports?$_query');
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _setRange(DateTime start, DateTime end) {
    setState(() {
      _start = start;
      _end = end;
    });
    _load();
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: _today().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range != null) _setRange(range.start, range.end);
  }

  /// Downloads the CSV or PDF and opens the share sheet (email, WhatsApp, Drive, …).
  Future<void> _share(String format) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sharing = true);
    try {
      final bytes = await Api.download('/reports/export?format=$format&$_query');
      final name = 'arrivo-visits-${toApiDay(_start)}-to-${toApiDay(_end)}.$format';
      await SharePlus.instance.share(ShareParams(
        files: [
          XFile.fromData(Uint8List.fromList(bytes), mimeType: format == 'pdf' ? 'application/pdf' : 'text/csv'),
        ],
        fileNameOverrides: [name],
        subject: 'Visitor report ${formatDay(_start)} – ${formatDay(_end)}',
      ));
    } on ApiException catch (e) {
      showMessage(messenger, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final summary = data?['summary'] ?? {};
    final visits = data == null ? <Visit>[] : visitsFrom(data['visits']);

    return DashboardPage(
      title: 'Reports',
      subtitle: '${data?['scope'] ?? ''} · ${formatDay(_start)} – ${formatDay(_end)}',
      loading: data == null,
      error: _error,
      onRefresh: _load,
      stats: [
        StatItem(Icons.event_note_outlined, 'Visits', '${summary['total'] ?? 0}', AppColors.primary),
        StatItem(Icons.how_to_reg_outlined, 'Arrived', '${summary['arrived'] ?? 0}', AppColors.info),
        StatItem(Icons.verified_user_outlined, 'ID verified', '${summary['id_verified'] ?? 0}', AppColors.success),
        StatItem(Icons.timer_outlined, 'Average wait', formatMinutes((summary['avg_wait_seconds'] as num?)?.round()),
            AppColors.orange),
      ],
      children: data == null
          ? []
          : [
              _filters(data),
              Section(
                title: 'Visits per day',
                icon: Icons.bar_chart_rounded,
                children: [_DayChart(days: data['per_day'])],
              ),
              Section(
                title: 'Per host',
                icon: Icons.groups_outlined,
                emptyText: 'No visits in this range.',
                children: [for (final row in data['per_host']) _hostRow(row)],
              ),
              Section(
                title: 'Visits (${summary['total']})',
                icon: Icons.event_note_outlined,
                emptyText: 'No visits match these filters.',
                trailing: data['truncated'] == true
                    ? const Text('Latest only', style: TextStyle(color: AppColors.muted, fontSize: 12))
                    : null,
                children: [
                  for (final v in visits.take(100))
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

  Widget _filters(Map<String, dynamic> data) {
    final today = _today();
    return Section(
      title: 'Filters and download',
      icon: Icons.tune_rounded,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final MapEntry(key: label, value: days) in _presets.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: _end == today && _start == today.subtract(Duration(days: days)),
                  onSelected: (_) => _setRange(today.subtract(Duration(days: days)), today),
                ),
              ActionChip(
                avatar: const Icon(Icons.date_range_rounded, size: 18),
                label: const Text('Pick dates'),
                onPressed: _pickRange,
              ),
            ]),
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              initialValue: _hostId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Host', prefixIcon: Icon(Icons.badge_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('All hosts')),
                for (final h in data['hosts']) DropdownMenuItem(value: h['id'] as int, child: Text(h['full_name'])),
              ],
              onChanged: (value) {
                setState(() => _hostId = value);
                _load();
              },
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sharing ? null : () => _share('csv'),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('CSV'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _sharing ? null : () => _share('pdf'),
                  icon: _sharing
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('PDF'),
                ),
              ),
            ]),
          ]),
        ),
      ],
    );
  }

  Widget _hostRow(dynamic row) {
    final escalated = row['escalated'] as int;
    return ListTile(
      leading: Avatar(name: row['host']['full_name']),
      title: Text(row['host']['full_name'], style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${row['visits']} visits · ${row['arrived']} arrived · average wait '
        '${formatMinutes((row['avg_wait_seconds'] as num?)?.round())}',
      ),
      trailing: escalated > 0
          ? Chip(
              label: Text('$escalated escalated'),
              backgroundColor: AppColors.orangeSoft,
              side: BorderSide.none,
              labelStyle: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600),
            )
          : null,
    );
  }
}

/// One bar per day; the bars grow in when the page opens.
class _DayChart extends StatelessWidget {
  const _DayChart({required this.days});

  final List<dynamic> days;

  @override
  Widget build(BuildContext context) {
    final counts = [for (final d in days) d['visits'] as int];
    final most = counts.fold(1, (a, b) => a > b ? a : b);
    final every = (days.length / 7).ceil(); // label at most ~7 days

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: SizedBox(
        height: 150,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, day) in days.indexed)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (counts[i] > 0)
                  Text('${counts[i]}', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: counts[i] / most),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) => Container(
                    height: 2 + 100 * value,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.violet, AppColors.primary],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 14,
                  child: Text(
                    i % every == 0 ? formatDay(DateTime.parse(day['date'])) : '',
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    softWrap: false,
                    style: const TextStyle(fontSize: 9.5, color: AppColors.muted),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
