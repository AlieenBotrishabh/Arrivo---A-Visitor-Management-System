import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../services/auth.dart';
import '../services/biometrics.dart';
import '../theme.dart';
import '../utils/format.dart';
import 'avatar.dart';

/// Bottom sheet opened by tapping your name: account details, fingerprint unlock, sign out.
Future<void> showProfileSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _ProfileSheet(pageContext: context),
  );
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet({required this.pageContext});

  final BuildContext pageContext; // still there after the sheet closes, for signing out

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  bool? _available; // null while checking
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final available = await Biometrics.available();
    final enabled = await Biometrics.choice() == true;
    if (!mounted) return;
    setState(() {
      _available = available;
      _enabled = enabled;
    });
  }

  Future<void> _toggle(bool on) async {
    // Turning it on asks for a fingerprint first, so it's known to work.
    if (on && !await Biometrics.unlock()) return;
    await Biometrics.setEnabled(on);
    if (mounted) setState(() => _enabled = on);
  }

  @override
  Widget build(BuildContext context) {
    final user = Auth.user!;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Avatar(name: user.fullName, size: 64),
          const SizedBox(height: 12),
          Text(user.fullName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(user.email, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Text(humanize(user.role),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ),
          const SizedBox(height: 18),
          if (_available == true)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: SwitchListTile(
                value: _enabled,
                onChanged: _toggle,
                secondary: const Icon(Icons.fingerprint_rounded, color: AppColors.primary),
                title: const Text('Fingerprint / face unlock', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Open Arrivo without typing your password'),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: AppButtons.danger,
              onPressed: () {
                Navigator.pop(context);
                signOut(widget.pageContext);
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ),
        ]),
      ),
    );
  }
}
