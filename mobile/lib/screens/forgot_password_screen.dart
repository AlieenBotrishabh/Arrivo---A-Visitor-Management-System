import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/api.dart';
import '../services/auth.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/section.dart';

/// Forgot password: (1) email -> a 6-digit code is emailed, (2) code + new password.
/// Closes with the email when the password is changed, so the login screen can fill it in.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.email = ''});

  final String email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  final _shakeKey = GlobalKey<ShakeState>();
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _codeSent = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {})); // update the strength meter
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return; // e.g. Enter pressed twice
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      _shakeKey.currentState?.shake();
      HapticFeedback.heavyImpact();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (!_emailForm.currentState!.validate()) return _shakeKey.currentState?.shake();
    await _run(() async {
      await Auth.sendResetCode(_email.text.trim());
      if (!mounted) return;
      setState(() => _codeSent = true);
      _startResendTimer();
    });
  }

  Future<void> _changePassword() async {
    if (_code.text.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from the email.');
      return _shakeKey.currentState?.shake();
    }
    if (!_resetForm.currentState!.validate()) return _shakeKey.currentState?.shake();
    await _run(() async {
      await Auth.resetPassword(_email.text.trim(), _code.text, _password.text);
      if (!mounted) return;
      await showSuccess(context, 'Password changed');
      if (mounted) Navigator.pop(context, _email.text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Reset password')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          FadeSlideIn(child: _header()),
          const SizedBox(height: 24),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(padding: const EdgeInsets.only(bottom: 16), child: ErrorBox(_error!)),
          ),
          Shake(
            key: _shakeKey,
            // Slide between the two steps
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0.15, 0), end: Offset.zero)
                      .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                  child: child,
                ),
              ),
              child: _codeSent ? _resetStep() : _emailStep(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header() {
    return Column(children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: Container(
          key: ValueKey(_codeSent),
          width: 78,
          height: 78,
          decoration: const BoxDecoration(gradient: AppColors.headerGradient, shape: BoxShape.circle),
          child: Icon(_codeSent ? Icons.mark_email_read_outlined : Icons.lock_reset_rounded,
              color: Colors.white, size: 38),
        ),
      ),
      const SizedBox(height: 16),
      Text(_codeSent ? 'Check your email' : 'Forgot your password?',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Text(
        _codeSent
            ? 'We sent a 6-digit code to ${_email.text.trim()}. It works for 15 minutes.'
            : "Enter your work email and we'll send you a code to set a new password.",
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.muted),
      ),
    ]);
  }

  Widget _emailStep() {
    return Form(
      key: _emailForm,
      child: Column(key: const ValueKey('email'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onFieldSubmitted: (_) => _sendCode(),
          validator: (value) => (value ?? '').contains('@') ? null : 'Enter your email',
          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
        ),
        const SizedBox(height: 20),
        _BusyButton(label: 'Send code', busy: _busy, onPressed: _sendCode),
      ]),
    );
  }

  Widget _resetStep() {
    return Form(
      key: _resetForm,
      child: Column(key: const ValueKey('reset'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CodeInput(controller: _code, onCompleted: (_) => FocusScope.of(context).nextFocus()),
        const SizedBox(height: 6),
        Align(
          child: TextButton(
            onPressed: _resendIn > 0 || _busy ? null : _sendCode,
            child: Text(_resendIn > 0 ? 'Send a new code in ${_resendIn}s' : 'Send a new code'),
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _password,
          obscureText: _hidePassword,
          autofillHints: const [AutofillHints.newPassword],
          validator: (value) => (value ?? '').length < 8 ? 'Use at least 8 characters' : null,
          decoration: InputDecoration(
            labelText: 'New password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
              icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            ),
          ),
        ),
        const SizedBox(height: 10),
        PasswordStrength(password: _password.text),
        const SizedBox(height: 14),
        TextFormField(
          controller: _confirm,
          obscureText: _hidePassword,
          onFieldSubmitted: (_) => _changePassword(),
          validator: (value) => value == _password.text ? null : "The passwords don't match",
          decoration: const InputDecoration(labelText: 'Repeat new password', prefixIcon: Icon(Icons.lock_outline_rounded)),
        ),
        const SizedBox(height: 22),
        _BusyButton(label: 'Change password', busy: _busy, onPressed: _changePassword),
      ]),
    );
  }
}

class _BusyButton extends StatelessWidget {
  const _BusyButton({required this.label, required this.busy, required this.onPressed});

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(label),
      ),
    );
  }
}

/// Six boxes for a 6-digit code. Typing, pasting and the phone's "fill code from email" all work.
class CodeInput extends StatefulWidget {
  const CodeInput({super.key, required this.controller, this.onCompleted});

  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;

  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _changed() {
    setState(() {});
    if (widget.controller.text.length == 6) widget.onCompleted?.call(widget.controller.text);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    return Stack(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < 6; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 46,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: i < code.length ? AppColors.primarySoft : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _focus.hasFocus && i == code.length.clamp(0, 5) ? AppColors.primary : AppColors.border,
                width: _focus.hasFocus && i == code.length.clamp(0, 5) ? 2 : 1,
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
              child: Text(
                i < code.length ? code[i] : '',
                key: ValueKey('$i-${i < code.length ? code[i] : ''}'),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ]),
      // The real (invisible) text field on top, so taps and paste work anywhere.
      Positioned.fill(
        child: Opacity(
          opacity: 0,
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            showCursor: false,
            enableInteractiveSelection: true,
            decoration: const InputDecoration(border: InputBorder.none, filled: false, counterText: ''),
          ),
        ),
      ),
    ]);
  }
}

/// Coloured bars showing how strong a new password is.
class PasswordStrength extends StatelessWidget {
  const PasswordStrength({super.key, required this.password});

  final String password;

  int get _score {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(password) && RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return (score * 4 / 5).ceil(); // 0..4
  }

  @override
  Widget build(BuildContext context) {
    final score = _score;
    const labels = ['', 'Weak', 'Fair', 'Good', 'Strong'];
    const colors = [AppColors.border, AppColors.danger, AppColors.warning, AppColors.info, AppColors.success];
    return Row(children: [
      for (var i = 0; i < 4; i++)
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 6,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(
              color: i < score ? colors[score] : AppColors.border,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      SizedBox(
        width: 52,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(labels[score],
              key: ValueKey(score),
              textAlign: TextAlign.right,
              style: TextStyle(color: colors[score], fontWeight: FontWeight.w600, fontSize: 12.5)),
        ),
      ),
    ]);
  }
}
