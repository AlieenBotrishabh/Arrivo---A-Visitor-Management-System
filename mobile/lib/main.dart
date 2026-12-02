import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'routes.dart';
import 'screens/login_screen.dart';
import 'services/auth.dart';
import 'theme.dart';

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

/// Signs in with the saved token if possible, otherwise shows the login screen.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  final Future<User?> _session = Auth.restore();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: _session,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snapshot.data;
        return user == null ? const LoginScreen() : homeFor(user);
      },
    );
  }
}
