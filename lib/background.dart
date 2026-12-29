import 'package:flutter_background/flutter_background.dart';

/// Vordergrunddienst für den Server auf diesem Handy. false = läuft nur bei offener App.
Future<bool> keepServerAlive(bool on) async {
  try {
    if (!on) {
      if (FlutterBackground.isBackgroundExecutionEnabled) {
        await FlutterBackground.disableBackgroundExecution();
      }
      return false;
    }
    const config = FlutterBackgroundAndroidConfig(
      notificationTitle: 'Vendifind-Server läuft',
      notificationText: 'Zum Beenden in Vendifind unter Profil ausschalten.',
      enableWifiLock: true,
    );
    if (!await FlutterBackground.initialize(androidConfig: config)) return false;
    return await FlutterBackground.enableBackgroundExecution();
  } catch (_) {
    return false;
  }
}
