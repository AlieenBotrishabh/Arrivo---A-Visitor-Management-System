import 'package:material_ui/material_ui.dart';

import 'routes.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'services/auth.dart';
import 'services/biometrics.dart';
import 'services/branding.dart';
import 'theme.dart';
import 'widgets/brand.dart';

void main() => runApp(const ArrivoApp());

class ArrivoApp extends StatelessWidget {
  const ArrivoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arrivo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const StartScreen(),
    );
  }
}

/// Decides the first screen: fingerprint unlock, the saved sign-in, or the login screen.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final Future<Widget> _first = _chooseFirstScreen();

  Future<Widget> _chooseFirstScreen() async {
    // Keep the branded splash up for a moment, even on a fast phone.
    final minimumSplash = Future<void>.delayed(const Duration(milliseconds: 700));
    Branding.load(); // company logo, in the background
    Widget screen;
    if (await Auth.hasSavedSession() && await Biometrics.choice() == true && await Biometrics.available()) {
      screen = const LockScreen();
    } else {
      final user = await Auth.restore();
      screen = user == null ? const LoginScreen() : homeFor(user);
    }
    await minimumSplash;
    return screen;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _first,
      builder: (context, snapshot) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: snapshot.data ?? const SplashView(),
      ),
    );
  }
}
