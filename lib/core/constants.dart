/// App-wide constants for Room Craft AI.
class AppConstants {
  AppConstants._();

  // ── App Info ──────────────────────────────────────────────
  static const String appName = 'Room Craft AI';
  static const String appVersion = '0.1.0';

  // ── API ───────────────────────────────────────────────────
  /// Base URL for the backend server.
  /// Change this to your deployed URL in production.
  static const String baseUrl = 'http://10.141.1.25:5000';

  /// API path prefix used by the backend.
  static const String apiPrefix = '/api';

  static const Duration apiTimeout = Duration(seconds: 20);

  /// Longer timeout for AI operations (room analysis, chat).
  static const Duration aiTimeout = Duration(seconds: 60);

  // ── AR Defaults ───────────────────────────────────────────
  static const double arMinScale = 0.1;
  static const double arMaxScale = 1.5;
  static const int arMaxObjects = 6;

  /// Recommended max GLB model file size in bytes (50 MB).
  /// Models exceeding this size may cause frame drops on mid-range devices.
  static const int arMaxGlbSizeBytes = 50 * 1024 * 1024;

  // ── UI ────────────────────────────────────────────────────
  static const double defaultPadding = 16.0;
  static const double defaultRadius = 16.0;
}
