import 'package:material_ui/material_ui.dart';

import '../../services/api.dart';
import '../../theme.dart';
import '../../utils/format.dart';
import '../../widgets/section.dart';
import '../../widgets/status_badge.dart';

/// The visitor's QR pass, shown at reception on the day of the visit.
class PassScreen extends StatefulWidget {
  const PassScreen({super.key, required this.qrToken});

  final String qrToken;

  @override
  State<PassScreen> createState() => _PassScreenState();
}

class _PassScreenState extends State<PassScreen> {
  Map<String, dynamic>? _visit;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final visit = await Api.get('/portal/pass/${widget.qrToken}');
      if (mounted) setState(() => _visit = visit);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visit = _visit;
    return Scaffold(
      appBar: AppBar(title: const Text('Visitor pass')),
      body: visit == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Padding(padding: const EdgeInsets.all(24), child: ErrorBox(_error!)),
            )
          : ListView(padding: const EdgeInsets.all(20), children: [_pass(visit)]),
    );
  }

  Widget _pass(Map<String, dynamic> visit) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: const [BoxShadow(color: Color(0x14141827), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(children: [
        // Coloured top strip
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(gradient: AppColors.headerGradient),
          child: Column(children: [
            Text(
              visit['company_name'],
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const Text('Visitor pass', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        // QR code (it holds only the token, never personal data)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Image.network(
            Api.url('/portal/qr/${widget.qrToken}.png').toString(),
            width: 220,
            height: 220,
            errorBuilder: (context, error, stack) =>
                const Icon(Icons.qr_code_2_rounded, size: 160, color: AppColors.muted),
          ),
        ),
        Text(visit['visitor']['full_name'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        if ((visit['visitor']['company'] ?? '').isNotEmpty)
          Text(visit['visitor']['company'], style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 10),
        StatusBadge(visit['status']),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            DetailRow('When', formatDateTime(DateTime.parse(visit['expected_arrival']))),
            DetailRow('Host', visit['host_name']),
            DetailRow('Purpose', visit['purpose']),
            if (visit['meeting_room'] != null) DetailRow('Room', visit['meeting_room']),
            DetailRow('Code', widget.qrToken),
          ]),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          color: const Color(0xFFFAFBFD),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.place_outlined, color: AppColors.muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Go to the reception desk on the ground floor and show this QR code. '
                'Please bring a photo ID. The code works from '
                '${visit['qr_valid_before_minutes']} minutes before your visit.',
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
