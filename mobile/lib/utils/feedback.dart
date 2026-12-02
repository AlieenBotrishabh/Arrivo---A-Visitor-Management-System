import 'package:material_ui/material_ui.dart';

import '../services/api.dart';
import '../theme.dart';

/// Shows a short message at the bottom of the screen.
void showMessage(ScaffoldMessengerState messenger, String text, {bool error = false}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: error ? AppColors.danger : AppColors.text,
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ]),
    ));
}

/// Waits for an API call and shows its message (or the error).
/// Returns the response, or null if it failed.
Future<dynamic> runAction(BuildContext context, Future<dynamic> request) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final result = await request;
    final message = result is Map ? result['message'] : null;
    if (message is String) showMessage(messenger, message);
    return result ?? true;
  } on ApiException catch (e) {
    showMessage(messenger, e.message, error: true);
    return null;
  }
}
