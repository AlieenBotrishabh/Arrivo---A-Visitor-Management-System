import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'screens/admin_screen.dart';
import 'screens/host_screen.dart';
import 'screens/login_screen.dart';
import 'screens/manager_screen.dart';
import 'screens/reception_screen.dart';
import 'screens/security_screen.dart';
import 'services/auth.dart';

/// The home screen for each role.
Widget homeFor(User user) => switch (user.role) {
      'ADMIN' => const AdminScreen(),
      'RECEPTIONIST' => const ReceptionScreen(),
      'SECURITY' => const SecurityScreen(),
      'MANAGER' => const ManagerScreen(),
      _ => const HostScreen(),
    };

/// Opens the user's home screen and clears the back stack.
void openHome(BuildContext context, User user) {
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => homeFor(user)), (_) => false);
}

Future<void> signOut(BuildContext context) async {
  await Auth.logout();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
}
