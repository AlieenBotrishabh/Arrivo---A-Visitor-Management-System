import 'package:material_ui/material_ui.dart';

import '../screens/scanner_screen.dart';
import '../screens/verify_screen.dart';
import '../services/api.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import 'motion.dart';
import 'section.dart';

/// Check-in takes three checks (MFA):
///   1. the QR pass: this sheet scans it or takes its code and asks the server about it
///      (POST /api/reception/checkin/lookup, QR rules from the design PDF, section 4.2);
///   2. a government ID and 3. a live photo: asked for on the verify screen.
/// After the check-in, a big animated tick confirms it.
Future<void> showCheckInSheet(BuildContext context, {required VoidCallback onCheckedIn}) async {
  final pass = await showModalBottomSheet<PassFound>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _CheckInSheet(),
  );
  if (pass == null || !context.mounted) return;
  await _verify(context, pass, onCheckedIn);
}

/// "Check in" button next to a visitor whose pass code we already know.
Future<void> checkInPass(BuildContext context, String token, {required VoidCallback onCheckedIn}) async {
  final found = await runAction(context, Api.post('/reception/checkin/lookup', {'qr_token': token}));
  if (found == null || !context.mounted) return;
  await _verify(context, PassFound(token, found), onCheckedIn);
}

Future<void> _verify(BuildContext context, PassFound pass, VoidCallback onCheckedIn) async {
  final message = await Navigator.push<String>(
    context,
    MaterialPageRoute(builder: (_) => VerifyScreen(pass: pass)),
  );
  if (message == null || !context.mounted) return;
  onCheckedIn();
  await showSuccess(context, message);
}

class _CheckInSheet extends StatefulWidget {
  const _CheckInSheet();

  @override
  State<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<_CheckInSheet> {
  final _shakeKey = GlobalKey<ShakeState>();
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _checkIn(String code) async {
    if (code.trim().isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final found = await Api.post('/reception/checkin/lookup', {'qr_token': code.trim()});
      if (mounted) Navigator.pop(context, PassFound(code.trim(), found));
    } on ApiException catch (e) {
      // e.g. "Invalid QR - register as a walk-in."
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
      _shakeKey.currentState?.shake();
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
    if (code != null) await _checkIn(code);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Check in a visitor', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Scan the QR pass, or type the code printed under it. Then check their ID and take a photo.', style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 20),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Shake(key: _shakeKey, child: ErrorBox(_error!)),
                ),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _scan,
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: const Text('Scan with camera'),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Row(children: [
            Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text('or type the code', style: TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
            Expanded(child: Divider()),
          ]),
        ),
        TextField(
          controller: _code,
          textInputAction: TextInputAction.done,
          onSubmitted: _checkIn,
          decoration: const InputDecoration(labelText: 'Code from the pass', prefixIcon: Icon(Icons.pin_outlined)),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy ? null : () => _checkIn(_code.text),
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Next: ID and photo'),
        ),
      ]),
    );
  }
}
