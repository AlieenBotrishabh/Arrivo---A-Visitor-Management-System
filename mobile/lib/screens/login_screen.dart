import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/auth.dart';
import '../services/biometrics.dart';
import '../theme.dart';
import '../utils/feedback.dart';
import '../utils/format.dart';
import '../widgets/avatar.dart';
import '../widgets/brand.dart';
import '../widgets/motion.dart';
import 'forgot_password_screen.dart';
import 'portal/register_screen.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shakeKey = GlobalKey<ShakeState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _hidePassword = true;
  bool _remember = true;
  bool _capsLock = false;
  bool _busy = false;
  bool _success = false;
  bool _submitted = false; // check fields as you type only after the first try
  String? _error;
  List<dynamic> _demoUsers = [];

  @override
  void initState() {
    super.initState();
    Auth.rememberedEmail().then((email) {
      if (!mounted) return;
      setState(() {
        _remember = email != null || _remember;
        if (email != null) _email.text = email;
      });
    });
    _loadDemoUsers();
    _passwordFocus.addListener(_checkCapsLock);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Demo accounts shown under the form while the server is in demo mode.
  Future<void> _loadDemoUsers() async {
    try {
      final users = await Api.get('/demo-users');
      if (mounted) setState(() => _demoUsers = users);
    } on ApiException {
      // Only a shortcut; signing in works without it.
    }
  }

  // ---------------------------------------------------------------- Caps Lock (hardware keyboards)
  bool _onKey(KeyEvent event) {
    _checkCapsLock();
    return false; // let the text field handle the key as usual
  }

  void _checkCapsLock() {
    final on = _passwordFocus.hasFocus &&
        HardwareKeyboard.instance.lockModesEnabled.contains(KeyboardLockMode.capsLock);
    if (on != _capsLock && mounted) setState(() => _capsLock = on);
  }

  // ---------------------------------------------------------------- sign in
  String? _checkEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email';
    if (!_emailPattern.hasMatch(email)) return 'That email doesn\'t look right';
    return null;
  }

  String? _checkPassword(String? value) => (value ?? '').isEmpty ? 'Enter your password' : null;

  Future<void> _signIn() async {
    if (_busy || _success) return; // e.g. Enter pressed twice
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) {
      _shakeKey.currentState?.shake();
      HapticFeedback.lightImpact();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    final email = _email.text.trim();
    final User user;
    try {
      user = await Auth.login(email, _password.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
      _shakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
      return;
    }

    TextInput.finishAutofillContext(); // lets the phone offer to save the password
    await Auth.rememberEmail(_remember ? email : null);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _success = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 450)); // show the tick
    if (!mounted) return;
    await _offerBiometrics();
    if (mounted) openHome(context, user);
  }

  /// After the first password sign-in, offer fingerprint / face unlock.
  Future<void> _offerBiometrics() async {
    if (await Biometrics.choice() != null || !await Biometrics.available() || !mounted) return;
    final turnOn = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => const _BiometricOffer(),
    );
    if (turnOn == true) {
      final confirmed = await Biometrics.unlock();
      await Biometrics.setEnabled(confirmed);
      if (confirmed && mounted) showMessage(ScaffoldMessenger.of(context), 'Fingerprint / face unlock is on.');
    } else if (turnOn == false) {
      await Biometrics.setEnabled(false);
    }
  }

  Future<void> _forgotPassword() async {
    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: _email.text.trim())),
    );
    if (email == null || !mounted) return;
    setState(() {
      _email.text = email;
      _password.clear();
      _error = null;
    });
    showMessage(ScaffoldMessenger.of(context), 'Password changed. Sign in with your new password.');
    _passwordFocus.requestFocus();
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
    final token = entered.split('/').where((part) => part.isNotEmpty).last; // a link ends with the code
    Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterScreen(inviteToken: token)));
  }

  // ---------------------------------------------------------------- layout
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: Stack(children: [
          // Gradient top area with drifting light
          SizedBox(
            height: 330,
            width: double.infinity,
            child: GradientBackdrop(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                const FadeSlideIn(child: Row(children: [
                  BrandLogo(size: 42),
                  SizedBox(width: 12),
                  Text('Arrivo', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
                ])),
                const SizedBox(height: 30),
                const FadeSlideIn(
                  delay: Duration(milliseconds: 80),
                  child: Text('Welcome back 👋',
                      style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 6),
                const FadeSlideIn(
                  delay: Duration(milliseconds: 140),
                  child: Text('Sign in to manage today\'s visitors.',
                      style: TextStyle(color: Colors.white70, fontSize: 15)),
                ),
                const SizedBox(height: 26),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 220),
                  offset: const Offset(0, 0.12),
                  child: Shake(key: _shakeKey, child: _formCard()),
                ),
                if (_demoUsers.isNotEmpty) FadeSlideIn(delay: const Duration(milliseconds: 380), child: _demoAccounts()),
                const SizedBox(height: 22),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 440),
                  child: OutlinedButton.icon(
                    onPressed: _openInvitation,
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text("I'm a visitor – open my invitation"),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _formCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x1F1E1B4B), blurRadius: 32, offset: Offset(0, 14))],
      ),
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Sign in', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Staff only. Visitors can open their invitation below.',
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 18),

            // Error from the server, slides open and closed
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(padding: const EdgeInsets.only(bottom: 14), child: _ErrorBanner(_error!)),
            ),

            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              autocorrect: false,
              onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
              validator: _checkEmail,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              focusNode: _passwordFocus,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              enableSuggestions: false,
              autocorrect: false,
              onFieldSubmitted: (_) => _signIn(),
              validator: _checkPassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                    child: Icon(
                      _hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      key: ValueKey(_hidePassword),
                    ),
                  ),
                ),
              ),
            ),

            // Caps Lock warning
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: !_capsLock
                  ? const SizedBox(width: double.infinity)
                  : const Padding(
                      padding: EdgeInsets.only(top: 8, left: 4),
                      child: Row(children: [
                        Icon(Icons.keyboard_capslock_rounded, size: 18, color: AppColors.warning),
                        SizedBox(width: 6),
                        Text('Caps Lock is on',
                            style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600)),
                      ]),
                    ),
            ),

            const SizedBox(height: 6),
            Row(children: [
              // "Remember me": the whole label is tappable
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _remember = !_remember),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Checkbox(
                      value: _remember,
                      onChanged: (value) => setState(() => _remember = value ?? false),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                    ),
                    const Text('Remember me'),
                  ]),
                ),
              ),
              const Spacer(),
              TextButton(onPressed: _forgotPassword, child: const Text('Forgot password?')),
            ]),
            const SizedBox(height: 10),
            _signInButton(),
          ]),
        ),
      ),
    );
  }

  /// Text -> spinner -> green tick.
  Widget _signInButton() {
    final Widget content;
    if (_success) {
      content = const Icon(Icons.check_rounded, key: ValueKey('done'), color: Colors.white, size: 26);
    } else if (_busy) {
      content = const SizedBox(
        key: ValueKey('busy'),
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
      );
    } else {
      content = const Text('Sign in', key: ValueKey('idle'));
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: _success
            ? const LinearGradient(colors: [AppColors.success, Color(0xFF22C55E)])
            : const LinearGradient(colors: [AppColors.primary, AppColors.violet]),
        boxShadow: [
          BoxShadow(
            color: (_success ? AppColors.success : AppColors.primary).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _busy || _success ? null : _signIn,
          child: Center(
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _demoAccounts() {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('DEMO ACCOUNTS · PASSWORD IS DEMO_PASSWORD IN backend/.env',
            style: TextStyle(color: AppColors.muted, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final u in _demoUsers)
            ActionChip(
              avatar: Avatar(name: u['full_name'], size: 24),
              label: Text('${u['full_name']} · ${humanize(u['role'])}'),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.border),
              onPressed: () {
                setState(() => _email.text = u['email']);
                _passwordFocus.requestFocus();
              },
            ),
        ]),
      ]),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: const TextStyle(color: Color(0xFF9B1C1C)))),
      ]),
    );
  }
}

/// Bottom sheet: "Unlock faster next time?"
class _BiometricOffer extends StatelessWidget {
  const _BiometricOffer();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.elasticOut,
          builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
          child: Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
            child: const Icon(Icons.fingerprint_rounded, color: AppColors.primary, size: 42),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Unlock faster next time?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'Use your fingerprint or face to open Arrivo instead of typing your password.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(
            child: OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Turn on')),
          ),
        ]),
      ]),
    );
  }
}
