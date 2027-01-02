/// Preise, Fotos, Betreiber, Verwaltung und Dev-Rechte in PostgreSQL, mit demselben
/// Verhalten wie die SQLite-Ablage. Tabellen: db/platform/selfhosted_details.sql
library;

import 'dart:typed_data';

import 'package:postgres/postgres.dart';

import 'admin.dart';
import 'dev.dart';
import 'store.dart';

/// Parameter als Konto-ID; der Umweg über text verträgt auch null.
String _id(String name) => 'cast(cast(@$name as text) as uuid)';

int _now() => DateTime.now().millisecondsSinceEpoch;

mixin PostgresDetails implements DetailStore, ClaimStore, AdminStore, DevStore {
  Pool<void> get pool;

  Future<List<Map<String, dynamic>>> _q(String sql, [Map<String, Object?>? values]) async => [
        for (final row in await pool.execute(Sql.named(sql), parameters: values))
          row.toColumnMap()
      ];

  /// Anzahl der geänderten Zeilen.
  Future<int> _x(String sql, [Map<String, Object?>? values]) async =>
      (await pool.execute(Sql.named(sql), parameters: values)).affectedRows;

  Future<void> _room(String table, [int max = 100000]) async {
    final rows = await _q('select count(*) as n from srv.$table');
    if ((rows.first['n'] as int) >= max) throw Rejected(507, 'Server ist voll.');
  }

  @override
  Future<Map<String, dynamic>> details(String machine, String? voter) async {
    final both = {'m': machine, 'v': voter};
    final products = await _q('''
      select p.id, p.name, p.cents, coalesce(p.created_by = ${_id('v')}, false) as own,
        exists (select 1 from srv.claims c where c.machine_id = p.machine_id
          and c.user_id = p.created_by and c.status = 'approved') as operator,
        (select count(*) from srv.votes v where v.product_id = p.id and v.value = 1) as up,
        (select count(*) from srv.votes v where v.product_id = p.id and v.value = -1) as down,
        coalesce((select value from srv.votes v
          where v.product_id = p.id and v.voter = ${_id('v')}), 0) as mine
      from srv.products p where p.machine_id = @m order by operator desc, p.id limit 200''', both);
    final confirmed = (await _q(
            'select count(*) as n, max(at) as last, '
            'coalesce(bool_or(voter = ${_id('v')}), false) as mine '
            'from srv.confirmations where machine_id = @m',
            both))
        .first;
    // Wer ein Foto gemeldet hat, sieht es nicht mehr. Die am besten bewerteten zuerst.
    final photos = await _q('''
      select * from (
        select p.id, p.created_by = ${_id('v')} as mine,
          (select count(*) from srv.photo_votes v where v.photo_id = p.id and v.value = 1) as up,
          (select count(*) from srv.photo_votes v where v.photo_id = p.id and v.value = -1) as down,
          coalesce((select value from srv.photo_votes v
            where v.photo_id = p.id and v.voter = ${_id('v')}), 0) as vote
        from srv.photos p where p.machine_id = @m and not exists (
          select 1 from srv.photo_reports r where r.photo_id = p.id and r.voter = ${_id('v')})
      ) x order by up - down desc, id desc limit 30''', both);
    // Meldungen zählen 14 Tage lang und nur, wenn seither niemand bestätigt hat.
    final problems = await _q(
        'select kind, at from srv.status where machine_id = @m and at > @since and at >= @last '
        'order by at desc',
        {
          'm': machine,
          'since': _now() - const Duration(days: 14).inMilliseconds,
          'last': confirmed['last'] ?? 0,
        });
    final own = await _q(
        'select kind from srv.status where machine_id = @m and voter = ${_id('v')}', both);
    final claim = await _q(
        'select status from srv.claims where machine_id = @m and user_id = ${_id('v')}', both);
    final verified = await _q(
        "select 1 from srv.claims where machine_id = @m and status = 'approved' limit 1",
        {'m': machine});
    final isOperator = await _isOperator(machine, voter);
    return {
      'operator': {
        'verified': verified.isNotEmpty,
        'mine': claim.isEmpty ? '' : claim.first['status'],
      },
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
            'operator': p['operator'],
            'removable': p['own'] == true || isOperator,
          }
      ],
      'confirmations': {
        'count': confirmed['n'],
        'last': confirmed['last'],
        'mine': confirmed['mine'],
      },
      'photos': [
        for (final p in photos)
          {'id': p['id'], 'mine': p['mine'] ?? false, 'up': p['up'], 'down': p['down'], 'vote': p['vote']}
      ],
    };
  }

  Future<bool> _isOperator(String machine, String? voter) async => (await _q(
          'select 1 from srv.claims where machine_id = @m and user_id = ${_id('v')} '
          "and status = 'approved'",
          {'m': machine, 'v': voter}))
      .isNotEmpty;

  @override
  Future<void> addProduct(String machine, String name, int cents, String voter) async {
    await _room('products');
    await _x(
        'insert into srv.products (machine_id, name, cents, created_by) '
        'values (@m, @name, @cents, ${_id('v')})',
        {'m': machine, 'name': name, 'cents': cents, 'v': voter});
  }

  Future<bool> _vote(String table, String column, String source, int target, String voter,
      int value) async {
    if ((await _q('select 1 from srv.$source where id = @id', {'id': target})).isEmpty) {
      return false;
    }
    if (value == 0) {
      await _x('delete from srv.$table where $column = @id and voter = ${_id('v')}',
          {'id': target, 'v': voter});
    } else {
      await _room(table);
      await _x(
          'insert into srv.$table values (@id, ${_id('v')}, @value) '
          'on conflict ($column, voter) do update set value = excluded.value',
          {'id': target, 'v': voter, 'value': value});
    }
    return true;
  }

  @override
  Future<bool> vote(int product, String voter, int value) =>
      _vote('votes', 'product_id', 'products', product, voter, value);

  @override
  Future<bool> votePhoto(int id, String voter, int value) =>
      _vote('photo_votes', 'photo_id', 'photos', id, voter, value);

  @override
  Future<void> confirm(String machine, String voter) async {
    await _room('confirmations');
    final values = {'m': machine, 'v': voter};
    await _x(
        'insert into srv.confirmations values (@m, ${_id('v')}, @at) '
        'on conflict (machine_id, voter) do update set at = excluded.at',
        {...values, 'at': _now()});
    await _x('delete from srv.status where machine_id = @m and voter = ${_id('v')}', values);
  }

  @override
  Future<void> setStatus(String machine, String voter, String kind) async {
    final values = {'m': machine, 'v': voter};
    if (kind.isEmpty) {
      await _x('delete from srv.status where machine_id = @m and voter = ${_id('v')}', values);
    } else {
      await _room('status');
      await _x(
          'insert into srv.status values (@m, ${_id('v')}, @kind, @at) '
          'on conflict (machine_id, voter) do update set kind = excluded.kind, at = excluded.at',
          {...values, 'kind': kind, 'at': _now()});
    }
  }

  @override
  Future<bool> deleteProduct(int id, String voter) async {
    final rows = await _q(
        'select machine_id, coalesce(created_by = ${_id('v')}, false) as own '
        'from srv.products where id = @id',
        {'id': id, 'v': voter});
    if (rows.isEmpty ||
        rows.first['own'] != true &&
            !await _isOperator(rows.first['machine_id'] as String, voter)) {
      return false;
    }
    await _x('delete from srv.products where id = @id', {'id': id});
    return true;
  }

  @override
  Future<List<String>> favorites(String voter) async => [
        for (final r in await _q(
            'select machine_id from srv.favorites where voter = ${_id('v')}', {'v': voter}))
          r['machine_id'] as String
      ];

  @override
  Future<void> setFavorite(String voter, String machine, bool on) async {
    final values = {'m': machine, 'v': voter};
    if (on) {
      await _room('favorites');
      await _x('insert into srv.favorites values (${_id('v')}, @m) on conflict do nothing', values);
    } else {
      await _x('delete from srv.favorites where voter = ${_id('v')} and machine_id = @m', values);
    }
  }

  @override
  Future<int> addPhoto(String machine, String voter, Uint8List data) async {
    await _room('photos', 300);
    final rows = await _q(
        'insert into srv.photos (machine_id, created_by, data) '
        'values (@m, ${_id('v')}, @data) returning id',
        {'m': machine, 'v': voter, 'data': TypedValue(Type.byteArray, data)});
    return rows.first['id'] as int;
  }

  @override
  Future<Uint8List?> photo(int id) async {
    final rows = await _q('select data from srv.photos where id = @id', {'id': id});
    return rows.isEmpty ? null : Uint8List.fromList(rows.first['data'] as List<int>);
  }

  @override
  Future<bool> reportPhoto(int id, String voter) async {
    if ((await _q('select 1 from srv.photos where id = @id', {'id': id})).isEmpty) return false;
    await _x('insert into srv.photo_reports values (@id, ${_id('v')}) on conflict do nothing',
        {'id': id, 'v': voter});
    return true;
  }

  @override
  Future<bool> deletePhoto(int id, String voter) async =>
      await _x('delete from srv.photos where id = @id and created_by = ${_id('v')}',
          {'id': id, 'v': voter}) >
      0;

  // Betreiber

  @override
  Future<void> requestClaim(String machine, String user, String name, String note) async {
    await _room('claims', 1000);
    await _x(
        'insert into srv.claims (machine_id, user_id, name, note, status, at) '
        "values (@m, ${_id('v')}, @name, @note, 'pending', @at) on conflict do nothing",
        {'m': machine, 'v': user, 'name': name, 'note': note, 'at': _now()});
  }

  @override
  Future<List<Map<String, dynamic>>> claims() => _q(
      'select c.id, c.machine_id, c.name, c.note, c.status, a.email from srv.claims c '
      "join srv.accounts a on a.user_id = c.user_id order by c.status = 'approved', c.at");

  @override
  Future<bool> decideClaim(int id, bool approve) async =>
      await _x(
          approve
              ? "update srv.claims set status = 'approved' where id = @id"
              : 'delete from srv.claims where id = @id',
          {'id': id}) >
      0;

  @override
  Future<List<String>> verifiedMachines() async => [
        for (final r in await _q(
            "select distinct machine_id from srv.claims where status = 'approved' limit 5000"))
          r['machine_id'] as String
      ];

  // Verwaltung

  @override
  Future<Map<String, dynamic>> adminData() async => {
        'claims': await claims(),
        'reports': await _q('select nr as id, name, note as text from srv.reports '
            'order by created_at desc limit 100'),
        'photos': await _q('select photo_id as id, count(*) as reports from srv.photo_reports '
            'group by photo_id order by reports desc limit 50'),
        'machines': await _q('select nr as "row", name, category, lat, lon from srv.machines '
            'order by created_at desc limit 100'),
      };

  @override
  Future<bool> adminAction(String action, int id) async {
    final values = {'id': id};
    switch (action) {
      case 'claim-approve':
        return decideClaim(id, true);
      case 'claim-reject':
        return decideClaim(id, false);
      case 'report-done':
        return (await _q('select srv.resolve_report(@id) as ok', values)).first['ok'] == true;
      case 'photo-delete':
        return await _x('delete from srv.photos where id = @id', values) > 0;
      case 'photo-keep':
        return await _x('delete from srv.photo_reports where photo_id = @id', values) > 0;
      case 'machine-delete':
        return (await _q('select srv.delete_machine(@id) as ok', values)).first['ok'] == true;
      default:
        return false;
    }
  }

  // Dev-Rechte

  Future<void> _audit(String text) =>
      _x('insert into srv.audit (at, text) values (@at, @text)', {'at': _now(), 'text': text});

  static ({Set<String> rights, int? expires}) _rights(Map<String, dynamic> r) {
    final expires = r['expires_at'] as int?;
    final expired = expires != null && expires <= _now();
    final rights = (r['rights'] as String).split(',').where(devRights.containsKey).toSet();
    return (rights: expired ? <String>{} : rights, expires: expires);
  }

  @override
  Future<({Set<String> rights, int? expires})> devLogin(
      String user, String device, String name, String tokenHash) async {
    final key = {'v': user, 'device': device};
    final found = await _q(
        'select 1 from srv.dev_devices where user_id = ${_id('v')} and device = @device', key);
    if (found.isEmpty) {
      await _room('dev_devices', 1000);
      final own = await _q(
          'select count(*) as n from srv.dev_devices where user_id = ${_id('v')}', {'v': user});
      if ((own.first['n'] as int) >= 10) throw Rejected(429, 'Zu viele Geräte.');
      await _x(
          'insert into srv.dev_devices (user_id, device, name, requested_at) '
          'values (${_id('v')}, @device, @name, @at) on conflict do nothing',
          {...key, 'name': name, 'at': _now()});
      await _audit('Dev-Anfrage: Gerät $name');
    }
    final rows = await _q(
        'update srv.dev_devices set token_hash = @hash, name = @name '
        'where user_id = ${_id('v')} and device = @device returning rights, expires_at',
        {...key, 'hash': tokenHash, 'name': name});
    return _rights(rows.first);
  }

  @override
  Future<({Set<String> rights, int? expires})?> devAccess(String tokenHash) async {
    final rows = await _q(
        'select rights, expires_at from srv.dev_devices where token_hash = @hash '
        'and user_id not in (select user_id from srv.blocked)',
        {'hash': tokenHash});
    return rows.isEmpty ? null : _rights(rows.first);
  }

  @override
  Future<List<Map<String, dynamic>>> devDevices() => _q(
      'select d.id, a.email, d.name, d.device, d.rights, d.expires_at, d.requested_at '
      'from srv.dev_devices d join srv.accounts a on a.user_id = d.user_id '
      "order by d.rights <> '', d.requested_at desc");

  @override
  Future<bool> grantDevice(int id, Set<String> rights, [DateTime? until]) async {
    final value = rights.where(devRights.containsKey).join(',');
    final changed = await _x(
        'update srv.dev_devices set rights = @rights, '
        'expires_at = cast(cast(@until as text) as bigint) where id = @id',
        {
          'id': id,
          'rights': value,
          'until': value.isEmpty ? null : until?.millisecondsSinceEpoch.toString(),
        });
    if (changed == 0) return false;
    await _audit(value.isEmpty
        ? 'Dev-Rechte entzogen: Gerät $id'
        : 'Dev-Rechte für Gerät $id: $value'
            '${until == null ? '' : ' bis ${until.toIso8601String()}'}');
    return true;
  }

  @override
  Future<bool> deleteDevice(int id) async {
    if (await _x('delete from srv.dev_devices where id = @id', {'id': id}) == 0) return false;
    await _audit('Gerät $id entfernt');
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> users() => _q(
      'select a.nr as id, a.email, exists (select 1 from srv.blocked b '
      'where b.user_id = a.user_id) as blocked from srv.accounts a order by a.email limit 1000');

  @override
  Future<bool> isBlocked(String user) async =>
      (await _q('select 1 from srv.blocked where user_id = ${_id('v')}', {'v': user})).isNotEmpty;

  /// Sperren beendet auch alle Anmeldungen.
  @override
  Future<bool> blockUser(int id, bool blocked) async {
    final rows = await _q('select user_id::text as u from srv.accounts where nr = @id', {'id': id});
    if (rows.isEmpty) return false;
    final user = {'v': rows.first['u']};
    if (blocked) {
      await _x('insert into srv.blocked values (${_id('v')}) on conflict do nothing', user);
      await _x('update srv.dev_devices set token_hash = null where user_id = ${_id('v')}', user);
      await _q('select app.end_sessions(${_id('v')})', user);
    } else {
      await _x('delete from srv.blocked where user_id = ${_id('v')}', user);
    }
    await _audit('Konto $id ${blocked ? 'gesperrt' : 'entsperrt'}');
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> auditLog() =>
      _q('select at, text from srv.audit order by id desc limit 300');
}
