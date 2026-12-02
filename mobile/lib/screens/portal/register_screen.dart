import 'package:material_ui/material_ui.dart';

import '../../services/api.dart';
import '../../theme.dart';
import '../../utils/format.dart';
import '../../widgets/form_sheet.dart';
import '../../widgets/section.dart';
import 'pass_screen.dart';

/// The visitor opens their invitation and fills in their details to get a QR pass.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.inviteToken});

  final String inviteToken;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _form = <String, dynamic>{};
  Map<String, dynamic>? _visit;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _openPass(String qrToken) {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PassScreen(qrToken: qrToken)));
  }

  Future<void> _load() async {
    try {
      final visit = await Api.get('/portal/${widget.inviteToken}');
      if (!mounted) return;
      // Already registered: go straight to the pass.
      if (visit['qr_token'] != null) {
        _openPass(visit['qr_token']);
        return;
      }
      setState(() {
        _visit = visit;
        _form['email'] = visit['invite_email'] ?? '';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Api.post('/portal/${widget.inviteToken}', _form);
      if (mounted) _openPass(result['qr_token']);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visit = _visit;
    return Scaffold(
      appBar: AppBar(title: const Text('Register your visit')),
      body: visit == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Padding(padding: const EdgeInsets.all(24), child: ErrorBox(_error!)),
            )
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text(
                "You're invited to ${visit['company_name']}",
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text('Fill in your details to get your QR pass.', style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(16)),
                child: Column(children: [
                  DetailRow('Host', visit['host_name']),
                  DetailRow('Purpose', visit['purpose']),
                  DetailRow('When', formatDateTime(DateTime.parse(visit['expected_arrival']))),
                  if (visit['meeting_room'] != null) DetailRow('Room', visit['meeting_room']),
                ]),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 16)],
              Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  textField(_form, 'full_name', 'Full name', required: true, icon: Icons.person_outline),
                  const SizedBox(height: 14),
                  textField(_form, 'company', 'Company', icon: Icons.business_outlined),
                  const SizedBox(height: 14),
                  textField(_form, 'phone', 'Phone',
                      required: true, icon: Icons.phone_outlined, keyboard: TextInputType.phone),
                  const SizedBox(height: 14),
                  textField(_form, 'email', 'Email',
                      required: true, icon: Icons.mail_outline, keyboard: TextInputType.emailAddress),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Register and get my pass'),
                  ),
                ]),
              ),
            ]),
    );
  }
}
