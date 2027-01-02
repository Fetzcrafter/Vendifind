/// Dev-Rechte je Konto und Gerät. Vergeben wird nur dort, wo der Server läuft.
library;

import 'dart:async';

/// Rechte und ihre Beschriftung in der Server-App.
const devRights = {
  'test': 'Beispiel- und Testautomat',
  'demos': 'Vorschau-Funktionen',
  'debug': 'Debug und Protokoll',
  'server': 'Server auf dem Handy',
};

abstract class DevStore {
  /// Merkt sich das Gerät. Ohne gültige Rechte bleibt es eine offene Anfrage.
  FutureOr<({Set<String> rights, int? expires})> devLogin(
      String user, String device, String name, String tokenHash);

  /// Rechte zu einem Dev-Token, null = Token unbekannt.
  FutureOr<({Set<String> rights, int? expires})?> devAccess(String tokenHash);

  /// Alle Geräte mit `id`, `email`, `name`, `device`, `rights`, `expires_at`.
  FutureOr<List<Map<String, dynamic>>> devDevices();

  /// Leere [rights] entziehen alles. false, wenn es den Eintrag nicht gibt.
  FutureOr<bool> grantDevice(int id, Set<String> rights, [DateTime? until]);
  FutureOr<bool> deleteDevice(int id);

  /// Konten mit `id`, `email`, `blocked`.
  FutureOr<List<Map<String, dynamic>>> users();
  FutureOr<bool> blockUser(int id, bool blocked);
  FutureOr<bool> isBlocked(String user);

  /// Neueste zuerst, mit `at` und `text`. Enthält nie Passwörter oder Tokens.
  FutureOr<List<Map<String, dynamic>>> auditLog();
}
