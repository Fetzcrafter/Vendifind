import 'dart:convert';
import 'dart:io';

/// Wird als HTTP-Antwort mit [status] zurückgegeben.
class Rejected implements Exception {
  Rejected(this.status, this.message);

  final int status;
  final String message;
}

/// Wo der Server Automaten und Meldungen ablegt.
abstract class Store {
  /// [box] ist Süd, West, Nord, Ost.
  Future<List<Map<String, dynamic>>> list(List<double>? box);

  /// Gleiche id zweimal legt nichts doppelt an; der Wahrheitswert sagt, ob neu.
  Future<(Map<String, dynamic>, bool)> add(Map<String, dynamic> machine, String? user);

  /// false, wenn der Automat unbekannt ist.
  Future<bool> report(String machineId, String text, String? user);

  Future<void> close() async {}
}

/// Ablage mit Konten: Schreiben geht dann nur angemeldet.
abstract class AccountStore extends Store {
  /// Liefert die Benutzer-ID oder null, wenn die Adresse vergeben ist.
  Future<String?> register(String email, String passwordHash);

  /// Benutzer-ID und Passwort-Hash.
  Future<(String, String)?> credentials(String email);
  Future<void> startSession(String user, String tokenHash);
  Future<String?> sessionUser(String tokenHash);
  Future<void> endSession(String tokenHash);
}

const _maxMachines = 10000;
const _maxReports = 10000;

/// Eine JSON-Datei, ohne Konten. Für die App und schnelle Tests.
class JsonStore extends Store {
  JsonStore(this.file) {
    if (!file.existsSync()) return;
    // Eine kaputte Datei nicht überschreiben, sondern beim Start scheitern.
    final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    for (final m in data['machines'] as List) {
      _machines[(m as Map<String, dynamic>)['id'] as String] = m;
    }
    _reports.addAll((data['reports'] as List).cast<Map<String, dynamic>>());
  }

  final File file;
  final Map<String, Map<String, dynamic>> _machines = {};
  final List<Map<String, dynamic>> _reports = [];

  int get count => _machines.length;

  void _save() {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp');
    tmp.writeAsStringSync(
        jsonEncode({'machines': _machines.values.toList(), 'reports': _reports}),
        flush: true);
    tmp.renameSync(file.path);
  }

  @override
  Future<List<Map<String, dynamic>>> list(List<double>? box) async {
    if (box == null) return _machines.values.toList();
    return _machines.values.where((m) {
      final lat = m['lat'] as num, lon = m['lon'] as num;
      return lat >= box[0] && lon >= box[1] && lat <= box[2] && lon <= box[3];
    }).toList();
  }

  @override
  Future<(Map<String, dynamic>, bool)> add(Map<String, dynamic> machine, String? user) async {
    final id = machine['id'] as String;
    final existing = _machines[id];
    if (existing != null) return (existing, false);
    if (_machines.length >= _maxMachines) throw Rejected(507, 'Server ist voll.');
    _machines[id] = machine;
    _save();
    return (machine, true);
  }

  @override
  Future<bool> report(String machineId, String text, String? user) async {
    if (!_machines.containsKey(machineId)) return false;
    if (_reports.length >= _maxReports) throw Rejected(507, 'Server ist voll.');
    _reports.add(
        {'machine': machineId, 'text': text, 'at': DateTime.now().toUtc().toIso8601String()});
    _save();
    return true;
  }
}

/// Konten in derselben Art Datei, zum Testen ohne Datenbank (z. B. auf dem Handy).
/// Für den echten Betrieb ist PostgreSQL gedacht.
class JsonAccountStore extends JsonStore implements AccountStore {
  JsonAccountStore(super.file) : accountFile = File('${file.path}.konten') {
    if (!accountFile.existsSync()) return;
    final data = jsonDecode(accountFile.readAsStringSync()) as Map<String, dynamic>;
    for (final e in (data['accounts'] as Map<String, dynamic>).entries) {
      _accounts[e.key] = (e.value as List).cast<String>();
    }
  }

  final File accountFile;

  /// E-Mail -> [Benutzer-ID, Passwort-Hash].
  final Map<String, List<String>> _accounts = {};

  /// Anmeldungen gelten bis zum Neustart.
  final Map<String, String> _sessions = {};

  @override
  Future<String?> register(String email, String passwordHash) async {
    if (_accounts.containsKey(email)) return null;
    if (_accounts.length >= 1000) throw Rejected(507, 'Server ist voll.');
    final id = 'u${_accounts.length + 1}';
    _accounts[email] = [id, passwordHash];
    accountFile.parent.createSync(recursive: true);
    accountFile.writeAsStringSync(jsonEncode({'accounts': _accounts}), flush: true);
    return id;
  }

  @override
  Future<(String, String)?> credentials(String email) async {
    final a = _accounts[email];
    return a == null ? null : (a[0], a[1]);
  }

  @override
  Future<void> startSession(String user, String tokenHash) async => _sessions[tokenHash] = user;

  @override
  Future<String?> sessionUser(String tokenHash) async => _sessions[tokenHash];

  @override
  Future<void> endSession(String tokenHash) async => _sessions.remove(tokenHash);
}
