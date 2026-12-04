import 'package:material_ui/material_ui.dart';

import 'api.dart';

/// The company's name and logo from GET /api/settings (public, no sign-in needed).
class Branding {
  /// e.g. "/api/branding/logo?v=20261204124700", or null when no logo is set.
  static final logoUrl = ValueNotifier<String?>(null);
  static final companyName = ValueNotifier<String>('');

  /// Loads the branding in the background; screens update when it arrives.
  static Future<void> load() async {
    try {
      final settings = await Api.get('/settings');
      logoUrl.value = settings['logo_url'];
      companyName.value = settings['company_name'] ?? '';
    } on ApiException {
      // Keep the Arrivo "A" if the server can't be reached.
    }
  }
}
