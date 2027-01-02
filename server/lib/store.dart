import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import 'admin.dart';
import 'dev.dart';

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

  Future<String?> passwordHash(String user);

  /// Beendet auch alle Anmeldungen des Kontos.
  Future<void> setPassword(String user, String passwordHash);

  /// Entfernt Konto, Anmeldungen, Favoriten, Stimmen und Fotos. Eingetragene Automaten,
  /// Preise und Meldungen bleiben ohne Bezug zum Konto.
  Future<void> deleteAccount(String user);
}

/// Preise, Stimmen, Bestätigungen, Favoriten und Fotos. Automaten werden nur über ihre ID
/// angesprochen, damit es auch für Einträge aus OpenStreetMap geht.
/// [voter] ist das Konto, ohne Konten eine zufällige Geräte-Kennung.
abstract class DetailStore {
  FutureOr<Map<String, dynamic>> details(String machine, String? voter);
  FutureOr<void> addProduct(String machine, String name, int cents, String voter);

  /// false, wenn es das Produkt nicht gibt. [value] 0 nimmt die Stimme zurück.
  FutureOr<bool> vote(int product, String voter, int value);
  FutureOr<void> confirm(String machine, String voter);
  FutureOr<void> setStatus(String machine, String voter, String kind);
  FutureOr<bool> deleteProduct(int id, String voter);
  FutureOr<List<String>> favorites(String voter);
  FutureOr<void> setFavorite(String voter, String machine, bool on);
  FutureOr<int> addPhoto(String machine, String voter, Uint8List data);
  FutureOr<Uint8List?> photo(int id);
  FutureOr<bool> reportPhoto(int id, String voter);

  /// false, wenn es das Foto nicht gibt. [value] 0 nimmt die Stimme zurück.
  FutureOr<bool> votePhoto(int id, String voter, int value);

  /// Nur eigene Fotos.
  FutureOr<bool> deletePhoto(int id, String voter);
}

const _maxMachines = 100000;
const _maxDetails = 100000;
const _maxPhotos = 300;
const _maxReports = 100000;
const _maxAccounts = 10000;

/// Eingebaute Datenbank (SQLite) in einer Datei, ohne Konten.
class SqliteStore extends Store implements DetailStore, AdminStore {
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
      create table if not exists products (
        id integer primary key autoincrement, machine_id text not null, name text not null,
        cents integer not null, created_by text not null);
      create index if not exists products_machine on products (machine_id);
      create table if not exists votes (
        product_id integer not null references products on delete cascade,
        voter text not null, value integer not null, primary key (product_id, voter));
      create table if not exists confirmations (
        machine_id text not null, voter text not null, at integer not null,
        primary key (machine_id, voter));
      create table if not exists status (
        machine_id text not null, voter text not null, kind text not null, at integer not null,
        primary key (machine_id, voter));
      create table if not exists claims (
        id integer primary key autoincrement, machine_id text not null, user_id text not null,
        name text not null, note text not null, status text not null, at integer not null,
        unique (machine_id, user_id));
      create table if not exists favorites (
        voter text not null, machine_id text not null, primary key (voter, machine_id));
      create table if not exists photos (
        id integer primary key autoincrement, machine_id text not null,
        created_by text not null, data blob not null);
      create index if not exists photos_machine on photos (machine_id);
      create table if not exists photo_votes (
        photo_id integer not null references photos on delete cascade,
        voter text not null, value integer not null, primary key (photo_id, voter));
      create table if not exists photo_reports (
        photo_id integer not null references photos on delete cascade,
        voter text not null, primary key (photo_id, voter));
    ''');
    return db;
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  int _rows(String table) => _db.select('select count(*) from $table').first.values.first as int;

  int get count => _rows('machines');

  /// Schreibt eine vollständige, in sich stimmige Kopie, auch während der Server läuft.
  /// Sie enthält E-Mail-Adressen und Passwort-Hashes.
  void backup(File target) {
    if (target.existsSync()) target.deleteSync();
    _db.execute('vacuum into ?', [target.path]);
  }

  /// Ersetzt die Ablage durch eine Sicherung; der Server muss beendet sein. Die bisherige
  /// bleibt als `.alt` liegen. Wirft [FormatException], wenn [source] keine Sicherung ist.
  static void restore(File source, File target) {
    try {
      final db = sqlite3.open(source.path, mode: OpenMode.readOnly);
      try {
        db.select('select id, name, category, lat, lon from machines limit 1');
        if (db.select('pragma quick_check').first.values.first != 'ok') {
          throw const FormatException('Die Datei ist beschädigt.');
        }
      } finally {
        db.close();
      }
    } on SqliteException {
      throw const FormatException('Das ist keine Vendifind-Sicherung.');
    }
    if (target.existsSync()) target.copySync('${target.path}.alt');
    for (final suffix in ['-wal', '-shm', '-journal']) {
      final extra = File('${target.path}$suffix');
      if (extra.existsSync()) extra.deleteSync();
    }
    source.copySync(target.path);
  }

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

  List<Map<String, dynamic>> _list(String sql) => [
        for (final r in _db.select(sql)) {...r}
      ];

  /// Automaten mit bestätigtem Betreiber, auch solche aus OpenStreetMap.
  List<String> verifiedMachines() => const [];

  /// Offene Betreiber-Anfragen; nur mit Konten gibt es welche.
  List<Map<String, dynamic>> claims() => const [];

  bool decideClaim(int id, bool approve) => false;

  @override
  Map<String, dynamic> adminData() => {
        'claims': claims(),
        'reports': _list('select r.rowid as id, m.name, r.text from reports r '
            'join machines m on m.id = r.machine_id order by r.at desc limit 100'),
        'photos': _list('select photo_id as id, count(*) as reports from photo_reports '
            'group by photo_id order by reports desc limit 50'),
        'machines': _list('select rowid as "row", name, category, lat, lon from machines '
            'order by created_at desc limit 100'),
      };

  @override
  bool adminAction(String action, int id) {
    switch (action) {
      case 'claim-approve':
        return decideClaim(id, true);
      case 'claim-reject':
        return decideClaim(id, false);
      case 'report-done':
        _db.execute('delete from reports where rowid = ?', [id]);
      case 'photo-delete':
        _db.execute('delete from photos where id = ?', [id]);
      case 'photo-keep':
        _db.execute('delete from photo_reports where photo_id = ?', [id]);
      case 'machine-delete':
        return _deleteMachine(id);
      default:
        return false;
    }
    return _db.updatedRows > 0;
  }

  /// Samt allem, was an der ID hängt. Meldungen, Stimmen löscht die Datenbank mit.
  bool _deleteMachine(int row) {
    final found = _db.select('select id from machines where rowid = ?', [row]);
    if (found.isEmpty) return false;
    final id = found.first['id'];
    _db.execute('begin');
    try {
      for (final table in ['products', 'photos', 'confirmations', 'status', 'favorites']) {
        _db.execute('delete from $table where machine_id = ?', [id]);
      }
      if (_db.select("select 1 from sqlite_master where name = 'claims'").isNotEmpty) {
        _db.execute('delete from claims where machine_id = ?', [id]);
      }
      _db.execute('delete from machines where id = ?', [id]);
      _db.execute('commit');
    } catch (_) {
      _db.execute('rollback');
      rethrow;
    }
    return true;
  }

  void _room(String table, [int max = _maxDetails]) {
    if (_rows(table) >= max) throw Rejected(507, 'Server ist voll.');
  }

  @override
  Map<String, dynamic> details(String machine, String? voter) {
    final products = _db.select('''
      select p.id, p.name, p.cents, p.created_by = ? as own,
        exists (select 1 from claims c where c.machine_id = p.machine_id
          and c.user_id = p.created_by and c.status = 'approved') as operator,
        (select count(*) from votes v where v.product_id = p.id and v.value = 1) as up,
        (select count(*) from votes v where v.product_id = p.id and v.value = -1) as down,
        coalesce((select value from votes v where v.product_id = p.id and v.voter = ?), 0) as mine
      from products p where p.machine_id = ? order by operator desc, p.id limit 200''',
        [voter, voter, machine]);
    final confirmed = _db.select(
        'select count(*) as n, max(at) as last, max(voter = ?) as mine '
        'from confirmations where machine_id = ?',
        [voter, machine]).first;
    // Wer ein Foto gemeldet hat, sieht es nicht mehr. Die am besten bewerteten zuerst.
    final photos = _db.select('''
      select id, created_by = ? as mine,
        (select count(*) from photo_votes v where v.photo_id = p.id and v.value = 1) as up,
        (select count(*) from photo_votes v where v.photo_id = p.id and v.value = -1) as down,
        coalesce((select value from photo_votes v where v.photo_id = p.id and v.voter = ?), 0)
          as vote
      from photos p where machine_id = ?
        and not exists (select 1 from photo_reports r where r.photo_id = p.id and r.voter = ?)
      order by up - down desc, id desc limit 30''', [voter, voter, machine, voter]);
    // Meldungen zählen 14 Tage lang und nur, wenn seither niemand bestätigt hat.
    final since = _now() - const Duration(days: 14).inMilliseconds;
    final problems = _db.select(
        'select kind, at from status where machine_id = ? and at > ? and at >= ? '
        'order by at desc',
        [machine, since, confirmed['last'] ?? 0]);
    final own = _db.select(
        'select kind from status where machine_id = ? and voter = ?', [machine, voter]);
    return {
      'operator': _operator(machine, voter),
      'status': {
        'count': problems.length,
        'kind': problems.isEmpty ? null : problems.first['kind'],
        'at': problems.isEmpty ? null : problems.first['at'],
        'mine': own.isEmpty ? '' : own.first['kind'],
      },
      'products': [
        for (final p in products)
          {
            'id': p['id'],
            'name': p['name'],
            'price': (p['cents'] as int) / 100,
            'up': p['up'],
            'down': p['down'],
            'mine': p['mine'],
            'operator': p['operator'] == 1,
            'removable': p['own'] == 1 || _isOperator(machine, voter),
          }
      ],
      'confirmations': {
        'count': confirmed['n'],
        'last': confirmed['last'],
        'mine': confirmed['mine'] == 1,
      },
      'photos': [
        for (final p in photos)
          {
            'id': p['id'],
            'mine': p['mine'] == 1,
            'up': p['up'],
            'down': p['down'],
            'vote': p['vote'],
          }
      ],
    };
  }

  @override
  void addProduct(String machine, String name, int cents, String voter) {
    _room('products');
    _db.execute('insert into products (machine_id, name, cents, created_by) values (?, ?, ?, ?)',
        [machine, name, cents, voter]);
  }

  @override
  bool vote(int product, String voter, int value) {
    if (_db.select('select 1 from products where id = ?', [product]).isEmpty) return false;
    if (value == 0) {
      _db.execute('delete from votes where product_id = ? and voter = ?', [product, voter]);
    } else {
      _room('votes');
      _db.execute('insert or replace into votes values (?, ?, ?)', [product, voter, value]);
    }
    return true;
  }

  @override
  void confirm(String machine, String voter) {
    _room('confirmations');
    _db.execute('insert or replace into confirmations values (?, ?, ?)', [machine, voter, _now()]);
    _db.execute('delete from status where machine_id = ? and voter = ?', [machine, voter]);
  }

  /// [kind] 'empty' oder 'broken'; leer nimmt die eigene Meldung zurück.
  @override
  void setStatus(String machine, String voter, String kind) {
    if (kind.isEmpty) {
      _db.execute('delete from status where machine_id = ? and voter = ?', [machine, voter]);
    } else {
      _room('status');
      _db.execute(
          'insert or replace into status values (?, ?, ?, ?)', [machine, voter, kind, _now()]);
    }
  }

  bool _isOperator(String machine, String? voter) => _db.select(
      "select 1 from claims where machine_id = ? and user_id = ? and status = 'approved'",
      [machine, voter]).isNotEmpty;

  /// Ob der Automat einen bestätigten Betreiber hat und wie weit die eigene Anfrage ist.
  Map<String, dynamic> _operator(String machine, String? voter) {
    final own = _db.select(
        'select status from claims where machine_id = ? and user_id = ?', [machine, voter]);
    return {
      'verified': _db.select("select 1 from claims where machine_id = ? and status = 'approved'",
          [machine]).isNotEmpty,
      'mine': own.isEmpty ? '' : own.first['status'],
    };
  }

  /// Eigenen Preis entfernen; bestätigte Betreiber dürfen alle an ihrem Automaten.
  @override
  bool deleteProduct(int id, String voter) {
    final rows = _db.select('select machine_id, created_by from products where id = ?', [id]);
    if (rows.isEmpty ||
        rows.first['created_by'] != voter &&
            !_isOperator(rows.first['machine_id'] as String, voter)) {
      return false;
    }
    _db.execute('delete from products where id = ?', [id]);
    return true;
  }

  @override
  List<String> favorites(String voter) => _db
      .select('select machine_id from favorites where voter = ?', [voter])
      .map((r) => r['machine_id'] as String)
      .toList();

  @override
  void setFavorite(String voter, String machine, bool on) {
    if (on) {
      _room('favorites');
      _db.execute('insert or ignore into favorites values (?, ?)', [voter, machine]);
    } else {
      _db.execute('delete from favorites where voter = ? and machine_id = ?', [voter, machine]);
    }
  }

  @override
  int addPhoto(String machine, String voter, Uint8List data) {
    _room('photos', _maxPhotos);
    _db.execute('insert into photos (machine_id, created_by, data) values (?, ?, ?)',
        [machine, voter, data]);
    return _db.lastInsertRowId;
  }

  @override
  Uint8List? photo(int id) {
    final rows = _db.select('select data from photos where id = ?', [id]);
    return rows.isEmpty ? null : rows.first['data'] as Uint8List;
  }

  @override
  bool reportPhoto(int id, String voter) {
    if (photo(id) == null) return false;
    _db.execute('insert or ignore into photo_reports values (?, ?)', [id, voter]);
    return true;
  }

  @override
  bool votePhoto(int id, String voter, int value) {
    if (_db.select('select 1 from photos where id = ?', [id]).isEmpty) return false;
    if (value == 0) {
      _db.execute('delete from photo_votes where photo_id = ? and voter = ?', [id, voter]);
    } else {
      _room('photo_votes');
      _db.execute('insert or replace into photo_votes values (?, ?, ?)', [id, voter, value]);
    }
    return true;
  }

  @override
  bool deletePhoto(int id, String voter) {
    _db.execute('delete from photos where id = ? and created_by = ?', [id, voter]);
    return _db.updatedRows > 0;
  }
}

/// Betreiber-Anfragen. Entschieden wird nur dort, wo der Server läuft, nie über das Netz.
abstract class ClaimStore {
  /// Offene zuerst.
  FutureOr<List<Map<String, dynamic>>> claims();
  FutureOr<bool> decideClaim(int id, bool approve);
  FutureOr<List<String>> verifiedMachines();
  FutureOr<void> requestClaim(String machine, String user, String name, String note);
}

/// Wie [SqliteStore], zusätzlich mit Konten.
class SqliteAccountStore extends SqliteStore implements AccountStore, ClaimStore, DevStore {
  SqliteAccountStore(super.file) {
    _db.execute('create table if not exists dev_devices (id integer primary key, '
        'user_id text not null, device text not null, name text not null, '
        "rights text not null default '', expires_at integer, token_hash text, "
        'requested_at integer not null, unique (user_id, device))');
    _db.execute('create table if not exists blocked (user_id text primary key)');
    _db.execute('create table if not exists audit (at integer not null, text text not null)');
  }

  void _audit(String text) {
    _db.execute('insert into audit values (?, ?)', [SqliteStore._now(), text]);
    _db.execute('delete from audit where rowid <= (select max(rowid) from audit) - 2000');
  }

  static ({Set<String> rights, int? expires}) _rights(Row r) {
    final expires = r['expires_at'] as int?;
    final expired = expires != null && expires <= SqliteStore._now();
    final rights = (r['rights'] as String).split(',').where(devRights.containsKey).toSet();
    return (rights: expired ? <String>{} : rights, expires: expires);
  }

  @override
  ({Set<String> rights, int? expires}) devLogin(
      String user, String device, String name, String tokenHash) {
    final found = _db.select(
        'select 1 from dev_devices where user_id = ? and device = ?', [user, device]);
    if (found.isEmpty) {
      _room('dev_devices', 1000);
      final own = _db.select('select count(*) from dev_devices where user_id = ?', [user]);
      if ((own.first.values.first as int) >= 10) throw Rejected(429, 'Zu viele Geräte.');
      _db.execute(
          'insert into dev_devices (user_id, device, name, requested_at) values (?, ?, ?, ?)',
          [user, device, name, SqliteStore._now()]);
      _audit('Dev-Anfrage: Konto $user, Gerät $name');
    }
    _db.execute('update dev_devices set token_hash = ?, name = ? where user_id = ? and device = ?',
        [tokenHash, name, user, device]);
    return _rights(_db.select(
        'select rights, expires_at from dev_devices where user_id = ? and device = ?',
        [user, device]).first);
  }

  @override
  ({Set<String> rights, int? expires})? devAccess(String tokenHash) {
    final rows = _db.select(
        'select rights, expires_at from dev_devices where token_hash = ? '
        'and user_id not in (select user_id from blocked)',
        [tokenHash]);
    return rows.isEmpty ? null : _rights(rows.first);
  }

  @override
  List<Map<String, dynamic>> devDevices() => [
        for (final r in _db.select(
            'select d.id, a.email, d.name, d.device, d.rights, d.expires_at, d.requested_at '
            'from dev_devices d join accounts a on a.id = cast(d.user_id as integer) '
            "order by d.rights != '', d.requested_at desc"))
          {...r}
      ];

  @override
  bool grantDevice(int id, Set<String> rights, [DateTime? until]) {
    final value = rights.where(devRights.containsKey).join(',');
    _db.execute('update dev_devices set rights = ?, expires_at = ? where id = ?',
        [value, value.isEmpty ? null : until?.millisecondsSinceEpoch, id]);
    if (_db.updatedRows == 0) return false;
    _audit(value.isEmpty
        ? 'Dev-Rechte entzogen: Gerät $id'
        : 'Dev-Rechte für Gerät $id: $value'
            '${until == null ? '' : ' bis ${until.toIso8601String()}'}');
    return true;
  }

  @override
  bool deleteDevice(int id) {
    _db.execute('delete from dev_devices where id = ?', [id]);
    if (_db.updatedRows == 0) return false;
    _audit('Gerät $id entfernt');
    return true;
  }

  @override
  List<Map<String, dynamic>> users() => [
        for (final r in _db.select('select a.id, a.email, '
            'exists (select 1 from blocked b where b.user_id = cast(a.id as text)) as blocked '
            'from accounts a order by a.email limit 1000'))
          {'id': r['id'], 'email': r['email'], 'blocked': r['blocked'] == 1}
      ];

  @override
  bool isBlocked(String user) =>
      _db.select('select 1 from blocked where user_id = ?', [user]).isNotEmpty;

  @override
  bool blockUser(int id, bool blocked) {
    if (_db.select('select 1 from accounts where id = ?', [id]).isEmpty) return false;
    if (blocked) {
      _db.execute('insert or ignore into blocked values (?)', ['$id']);
      _db.execute('delete from sessions where user_id = ?', ['$id']);
      _db.execute('update dev_devices set token_hash = null where user_id = ?', ['$id']);
    } else {
      _db.execute('delete from blocked where user_id = ?', ['$id']);
    }
    _audit('Konto $id ${blocked ? 'gesperrt' : 'entsperrt'}');
    return true;
  }

  @override
  List<Map<String, dynamic>> auditLog() => [
        for (final r in _db.select('select at, text from audit order by rowid desc limit 300'))
          {...r}
      ];

  @override
  void requestClaim(String machine, String user, String name, String note) {
    _room('claims', 1000);
    _db.execute(
        'insert or ignore into claims (machine_id, user_id, name, note, status, at) '
        "values (?, ?, ?, ?, 'pending', ?)",
        [machine, user, name, note, SqliteStore._now()]);
  }

  @override
  List<String> verifiedMachines() => [
        for (final r in _db.select(
            "select distinct machine_id from claims where status = 'approved' limit 5000"))
          r['machine_id'] as String
      ];

  /// Offene zuerst.
  @override
  List<Map<String, dynamic>> claims() => [
        for (final r in _db.select(
            'select c.id, c.machine_id, c.name, c.note, c.status, a.email from claims c '
            'join accounts a on a.id = cast(c.user_id as integer) '
            "order by c.status = 'approved', c.at"))
          {...r}
      ];

  /// Ablehnen oder Entziehen löscht die Anfrage. false, wenn es sie nicht gibt.
  @override
  bool decideClaim(int id, bool approve) {
    _db.execute(
        approve
            ? "update claims set status = 'approved' where id = ?"
            : 'delete from claims where id = ?',
        [id]);
    return _db.updatedRows > 0;
  }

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

  @override
  Future<String?> passwordHash(String user) async {
    final rows = _db.select('select password_hash from accounts where id = ?', [int.parse(user)]);
    return rows.isEmpty ? null : rows.first['password_hash'] as String;
  }

  @override
  Future<void> setPassword(String user, String passwordHash) async {
    _db.execute(
        'update accounts set password_hash = ? where id = ?', [passwordHash, int.parse(user)]);
    _db.execute('delete from sessions where user_id = ?', [user]);
    _db.execute('update dev_devices set token_hash = null where user_id = ?', [user]);
  }

  @override
  Future<void> deleteAccount(String user) async {
    _db.execute('begin');
    try {
      for (final sql in [
        'delete from sessions where user_id = ?',
        'delete from dev_devices where user_id = ?',
        'delete from blocked where user_id = ?',
        'delete from favorites where voter = ?',
        'delete from votes where voter = ?',
        'delete from confirmations where voter = ?',
        'delete from status where voter = ?',
        'delete from claims where user_id = ?',
        'delete from photo_reports where voter = ?',
        'delete from photo_votes where voter = ?',
        'delete from photos where created_by = ?',
        "update products set created_by = '' where created_by = ?",
        'update machines set created_by = null where created_by = ?',
        'update reports set user_id = null where user_id = ?',
      ]) {
        _db.execute(sql, [user]);
      }
      _db.execute('delete from accounts where id = ?', [int.parse(user)]);
      _db.execute('commit');
    } catch (_) {
      _db.execute('rollback');
      rethrow;
    }
  }
}
