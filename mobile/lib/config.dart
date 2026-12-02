import 'package:flutter/foundation.dart';

/// Where the FastAPI backend runs. Set it when you start the app:
///   flutter run --dart-define=API_URL=http://192.168.1.20:8000
const _apiUrl = String.fromEnvironment('API_URL');

/// Where the React website runs (used for invitation links the host copies).
const _webUrl = String.fromEnvironment('WEB_URL', defaultValue: 'http://localhost:5173');

String get apiUrl {
  if (_apiUrl.isNotEmpty) return _apiUrl;
  // The Android emulator reaches your computer at 10.0.2.2.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000';
  return 'http://localhost:8000';
}

String get webUrl => _webUrl;
