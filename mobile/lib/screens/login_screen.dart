import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../services/api.dart';
import '../services/auth.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/section.dart';
import 'portal/register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  List<dynamic> _demoUsers = [];

  @override
  void initState() {
    super.initState();
    _loadDemoUsers();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Demo accounts shown under the form (remove for production).
  Future<void> _loadDemoUsers() async {
    try {
      final users = await Api.get('/demo-users');
      if (mounted) setState(() => _demoUsers = users);
    } on ApiException {
      // The list is only a shortcut; signing in still works without it.
    }
  }

  Future<void> _signIn() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Please enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await Auth.login(_email.text.trim(), _password.text);
      if (mounted) openHome(context, user);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  /// Visitors type the code from their invitation link (or paste the whole link).
  Future<void> _openInvitation() async {
    var code = '';
    final entered = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open your invitation'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => code = value,
          decoration: const InputDecoration(
            labelText: 'Invitation code or link',
            helperText: 'You can find it in your invitation email.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, code.trim()), child: const Text('Continue')),
        ],
      ),
    );
    if (entered == null || entered.isEmpty || !mounted) return;

    // A full link ends with the code: .../portal/<code>
    final token = entered.split('/').where((part) => part.isNotEmpty).last;
    Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterScreen(inviteToken: token)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _hero(),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Sign in', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Staff only. Visitors can open their invitation below.',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 20),
              if (_error != null) ...[ErrorBox(_error!), const SizedBox(height: 16)],
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _signIn(),
                decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _signIn,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Sign in'),
              ),
              if (_demoUsers.isNotEmpty) ...[
                const SizedBox(height: 28),
                const Text(
                  'DEMO ACCOUNTS · PASSWORD IS DEMO_PASSWORD IN backend/.env',
                  style: TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final u in _demoUsers)
                    ActionChip(
                      avatar: Avatar(name: u['full_name'], size: 24),
                      label: Text('${u['full_name']} · ${humanize(u['role'])}'),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () => setState(() => _email.text = u['email']),
                    ),
                ]),
              ],
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: _openInvitation,
                icon: const Icon(Icons.qr_code_2_rounded),
                label: const Text("I'm a visitor – open my invitation"),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _hero() {
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                child: const Text('A', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
              ),
              const SizedBox(width: 10),
              const Text('Arrivo', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 36),
            const Text(
              'Welcome every visitor, on time.',
              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, height: 1.2),
            ),
            const SizedBox(height: 10),
            const Text(
              'Invitations, QR check-in, walk-in approvals and host alerts in one place.',
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ]),
        ),
      ),
    );
  }
}
