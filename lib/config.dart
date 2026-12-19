import 'package:flutter/foundation.dart';

/// Deployed backend (Render), used by release builds such as the Vercel site.
const kProductionApiBaseUrl = 'https://employee-backend-2w01.onrender.com/api';

/// API base URL (SPEC.md §6.3). Order of precedence:
///   1. `--dart-define=API_BASE_URL=...` (always wins)
///   2. release builds and all Android builds → [kProductionApiBaseUrl]
///      (an APK on a real phone cannot reach a backend on your PC)
///   3. web/desktop debug → the local backend (`php artisan serve`)
///
/// Android emulator against a local backend:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
class AppConfig {
  static const String _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _override;
    if (kReleaseMode) return kProductionApiBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return kProductionApiBaseUrl;
    }
    return 'http://localhost:8000/api';
  }
}
