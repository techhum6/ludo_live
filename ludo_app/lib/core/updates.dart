import 'dart:io';

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';

import 'push.dart';

/// Play Store in-app updates: when a newer version is on Google Play, the
/// player sees Google's "Update available" prompt inside the game.
///
/// Works only for installs that came from Google Play; for an APK installed
/// by hand the check fails quietly.
class Updates {
  Updates._();

  static bool _checked = false;

  /// Call from the home screen. Checks once per app launch.
  static Future<void> check() async {
    if (_checked || !Platform.isAndroid) return;
    _checked = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        // An update downloaded earlier but not yet installed: offer the restart.
        if (info.installStatus == InstallStatus.downloaded) _offerRestart();
        return;
      }
      // Priority 4–5 (set when uploading the release) means an important fix:
      // Google's full-screen update page. Otherwise a normal update prompt.
      if (info.updatePriority >= 4 && info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
      } else if (info.flexibleUpdateAllowed) {
        // Google's "Update available: Update / No thanks" prompt; the game keeps
        // running while it downloads, then we offer a quick restart.
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) _offerRestart();
      }
    } catch (e) {
      debugPrint('Update check skipped: $e');
    }
  }

  static void _offerRestart() {
    Push.messengerKey.currentState?.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF2A2170),
      duration: const Duration(days: 1),
      content: const Text('🎉 New version downloaded', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      action: SnackBarAction(
        label: 'RESTART',
        textColor: const Color(0xFFFFDE17),
        onPressed: () => InAppUpdate.completeFlexibleUpdate().catchError((_) {}),
      ),
    ));
  }
}
