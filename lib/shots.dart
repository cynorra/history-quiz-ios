import 'dart:io' show Platform;

/// Store screenshot mode: only in simulator builds made with SHOTS=true.
const screenshotMode = bool.fromEnvironment('SHOTS');

/// Which screen to open, and in which language.
final shot = screenshotMode ? Platform.environment['SHOT'] ?? '' : '';
final shotLanguage = screenshotMode ? Platform.environment['SHOT_LANG'] ?? '' : '';
