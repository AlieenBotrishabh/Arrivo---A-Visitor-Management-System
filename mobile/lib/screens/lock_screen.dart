import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../services/auth.dart';
import '../services/biometrics.dart';
import '../widgets/brand.dart';
import '../widgets/motion.dart';
import 'login_screen.dart';

/// Shown at start when fingerprint / face unlock is on: unlock to continue, or use the password.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);
  String? _name;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    Auth.savedName().then((name) {
      if (mounted) setState(() => _name = name);
    });
    // Ask straight away, like banking apps do.
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    if (!await Biometrics.unlock()) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    final user = await Auth.restore();
    if (!mounted) return;
    if (user != null) {
      openHome(context, user);
    } else {
      // The saved sign-in has expired or the server can't be reached.
      setState(() {
        _busy = false;
        _message = "Couldn't open your account. Check your connection, or sign in with your password.";
      });
    }
  }

  Future<void> _usePassword() async {
    await Auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final first = _name?.split(' ').first;
    return Scaffold(
      body: GradientBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              const Spacer(),
              const FadeSlideIn(child: BrandLogo(size: 64)),
              const SizedBox(height: 22),
              FadeSlideIn(
                delay: const Duration(milliseconds: 100),
                child: Text(
                  first == null ? 'Welcome back' : 'Welcome back, $first',
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              const FadeSlideIn(
                delay: Duration(milliseconds: 180),
                child: Text('Unlock with your fingerprint or face', style: TextStyle(color: Colors.white70, fontSize: 15)),
              ),
              const SizedBox(height: 48),
              // Pulsing fingerprint button
              GestureDetector(
                onTap: _unlock,
                child: AnimatedBuilder(
                  animation: _glow,
                  builder: (context, child) => Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.10 + _glow.value * 0.15),
                          blurRadius: 18 + _glow.value * 22,
                          spreadRadius: 2 + _glow.value * 8,
                        ),
                      ],
                    ),
                    child: child,
                  ),
                  child: _busy
                      ? const Padding(
                          padding: EdgeInsets.all(38),
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                        )
                      : const Icon(Icons.fingerprint_rounded, color: Colors.white, size: 64),
                ),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _message == null
                    ? const Text('Tap to unlock', key: ValueKey('tap'), style: TextStyle(color: Colors.white70))
                    : Text(_message!,
                        key: const ValueKey('msg'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
              ),
              const Spacer(),
              TextButton(
                onPressed: _usePassword,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Use password instead', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
