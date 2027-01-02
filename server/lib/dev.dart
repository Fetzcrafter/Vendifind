/// Dev-Rechte je Konto und Gerät. Vergeben wird nur dort, wo der Server läuft.
library;

/// Rechte und ihre Beschriftung in der Server-App.
const devRights = {
  'test': 'Beispiel- und Testautomat',
  'demos': 'Vorschau-Funktionen',
  'debug': 'Debug und Protokoll',
  'server': 'Server auf dem Handy',
};

abstract class DevStore {
  /// Merkt sich das Gerät. Ohne gültige Rechte bleibt es eine offene Anfrage.
  ({Set<String> rights, int? expires}) devLogin(
      String user, String device, String name, String tokenHash);

  /// Rechte zu einem Dev-Token, null = Token unbekannt.
  ({Set<String> rights, int? expires})? devAccess(String tokenHash);

  /// Alle Geräte mit `id`, `email`, `name`, `device`, `rights`, `expires_at`.
  List<Map<String, dynamic>> devDevices();

  /// Leere [rights] entziehen alles. false, wenn es den Eintrag nicht gibt.
  bool grantDevice(int id, Set<String> rights, [DateTime? until]);
  bool deleteDevice(int id);

  /// Konten mit `id`, `email`, `blocked`.
  List<Map<String, dynamic>> users();
  bool blockUser(int id, bool blocked);
  bool isBlocked(String user);

  /// Neueste zuerst, mit `at` und `text`. Enthält nie Passwörter oder Tokens.
  List<Map<String, dynamic>> auditLog();
}
