import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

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

const _maxMachines = 100000;
const _maxReports = 100000;
const _maxAccounts = 10000;

/// Eingebaute Datenbank (SQLite) in einer Datei, ohne Konten.
class SqliteStore extends Store {
  SqliteStore(File file) : _db = _open(file);

  final Database _db;

  static Database _open(File file) {
    file.parent.createSync(recursive: true);
    final db = sqlite3.open(file.path);
    db.execute('pragma journal_mode = wal');
    db.execute('pragma foreign_keys = on');
    db.execute('''
      create table if not exists machines (
        id text primary key, name text not null, category text not null,
        lat real not null, lon real not null, description text not null,
        hours text, created_by text, created_at integer not null);
      create index if not exists machines_position on machines (lat, lon);
      create table if not exists reports (
        machine_id text not null references machines on delete cascade,
        user_id text, text text not null, at integer not null);
      create table if not exists accounts (
        id integer primary key autoincrement, email text not null unique,
        password_hash text not null);
      create table if not exists sessions (
        token_hash text primary key, user_id text not null, expires_at integer not null);
    ''');
    return db;
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  int _rows(String table) => _db.select('select count(*) from $table').first.values.first as int;

  int get count => _rows('machines');

  static Map<String, dynamic> _machine(Row r) => {
        'id': r['id'],
        'name': r['name'],
        'category': r['category'],
        'lat': r['lat'],
        'lon': r['lon'],
        'source': 'user',
        'description': r['description'],
        'hours': r['hours'],
        'verified': false,
      };

  @override
  Future<List<Map<String, dynamic>>> list(List<double>? box) async {
    final area = box == null ? '' : 'where lat >= ? and lon >= ? and lat <= ? and lon <= ?';
    return _db
        .select('select * from machines $area order by created_at desc limit 5000', box ?? [])
        .map(_machine)
        .toList();
  }

  @override
  Future<(Map<String, dynamic>, bool)> add(Map<String, dynamic> machine, String? user) async {
    final existing = _db.select('select * from machines where id = ?', [machine['id']]);
    if (existing.isNotEmpty) return (_machine(existing.first), false);
    if (count >= _maxMachines) throw Rejected(507, 'Server ist voll.');
    _db.execute('insert into machines values (?, ?, ?, ?, ?, ?, ?, ?, ?)', [
      machine['id'],
      machine['name'],
      machine['category'],
      machine['lat'],
      machine['lon'],
      machine['description'],
      machine['hours'],
      user,
      _now(),
    ]);
    return (machine, true);
  }

  @override
  Future<bool> report(String machineId, String text, String? user) async {
    if (_db.select('select 1 from machines where id = ?', [machineId]).isEmpty) return false;
    if (_rows('reports') >= _maxReports) throw Rejected(507, 'Server ist voll.');
    _db.execute('insert into reports values (?, ?, ?, ?)', [machineId, user, text, _now()]);
    return true;
  }

  @override
  Future<void> close() async => _db.close();
}

/// Wie [SqliteStore], zusätzlich mit Konten.
class SqliteAccountStore extends SqliteStore implements AccountStore {
  SqliteAccountStore(super.file);

  @override
  Future<String?> register(String email, String passwordHash) async {
    if (_rows('accounts') >= _maxAccounts) throw Rejected(507, 'Server ist voll.');
    _db.execute('insert or ignore into accounts (email, password_hash) values (?, ?)',
        [email, passwordHash]);
    return _db.updatedRows == 0 ? null : '${_db.lastInsertRowId}';
  }

  @override
  Future<(String, String)?> credentials(String email) async {
    final rows = _db.select('select id, password_hash from accounts where email = ?', [email]);
    if (rows.isEmpty) return null;
    return ('${rows.first['id']}', rows.first['password_hash'] as String);
  }

  @override
  Future<void> startSession(String user, String tokenHash) async {
    _db.execute('delete from sessions where expires_at < ?', [SqliteStore._now()]);
    _db.execute('insert into sessions values (?, ?, ?)', [
      tokenHash,
      user,
      DateTime.now().add(const Duration(days: 90)).millisecondsSinceEpoch,
    ]);
  }

  @override
  Future<String?> sessionUser(String tokenHash) async {
    final rows = _db.select('select user_id from sessions where token_hash = ? and expires_at > ?',
        [tokenHash, SqliteStore._now()]);
    return rows.isEmpty ? null : rows.first['user_id'] as String;
  }

  @override
  Future<void> endSession(String tokenHash) async =>
      _db.execute('delete from sessions where token_hash = ?', [tokenHash]);
}
