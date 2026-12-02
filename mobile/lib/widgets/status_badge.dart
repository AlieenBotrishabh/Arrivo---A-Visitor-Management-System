import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils/format.dart';

/// Coloured pill showing a visit status, e.g. "Checked in".
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (foreground, background) = AppColors.status(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(99)),
      child: Text(
        humanize(status),
        style: TextStyle(color: foreground, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
