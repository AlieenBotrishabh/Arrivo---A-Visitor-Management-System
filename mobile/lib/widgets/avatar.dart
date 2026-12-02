import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils/format.dart';

/// Round badge with a person's initials.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.name,
    this.size = 40,
    this.background = AppColors.primarySoft,
    this.foreground = AppColors.primary,
  });

  final String name;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        initials(name),
        style: TextStyle(color: foreground, fontWeight: FontWeight.w700, fontSize: size * 0.36),
      ),
    );
  }
}
