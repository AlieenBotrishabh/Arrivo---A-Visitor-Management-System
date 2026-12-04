import 'package:material_ui/material_ui.dart';

import '../services/api.dart';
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

/// The visitor's check-in photo (loaded with the sign-in token), or their initials before check-in.
/// Tap the photo to see it bigger.
class VisitorPhoto extends StatelessWidget {
  const VisitorPhoto({super.key, required this.name, this.photoUrl, this.size = 40});

  final String name;
  final String? photoUrl; // e.g. /api/visits/3/photo
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    if (url == null) return Avatar(name: name, size: size);
    final initialsAvatar = Avatar(name: name, size: size);
    return GestureDetector(
      onTap: () => showPhoto(context, url, name),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Image.network(
          Api.link(url),
          headers: Api.authHeaders,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => initialsAvatar,
        ),
      ),
    );
  }
}

/// A protected photo shown full width in a dialog.
void showPhoto(BuildContext context, String url, String title) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.network(Api.link(url), headers: Api.authHeaders, fit: BoxFit.cover),
        ListTile(
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
        ),
      ]),
    ),
  );
}

/// Green "Aadhaar •••• 0124" chip: the ID was checked at reception.
class IdChip extends StatelessWidget {
  const IdChip({super.key, required this.label, required this.number});

  final String label;
  final String number;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: AppColors.successSoft, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified_outlined, size: 13, color: AppColors.success),
        const SizedBox(width: 4),
        Text('$label $number',
            style: const TextStyle(color: AppColors.success, fontSize: 11.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
