import 'package:postgres/postgres.dart';

import 'postgres_details.dart';
import 'store.dart';

final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false);

/// Ablage in PostgreSQL mit dem Schema aus db/. Bei Automaten und Meldungen prüft die
/// Datenbank die Rechte, alles unter `srv` ist nur für den Server.
class PostgresStore extends AccountStore with PostgresDetails {
  PostgresStore._(this._pool);

  final Pool<void> _pool;

  @override
  Pool<void> get pool => _pool;

  /// [url]: postgres://vendifind_server@localhost:5432/vendifind
  static Future<PostgresStore> open(String url, {String? password}) async {
    final uri = Uri.parse(url);
    final info = uri.userInfo.split(':');
    final pool = Pool<void>.withEndpoints([
      Endpoint(
        host: uri.host,
        port: uri.hasPort ? uri.port : 5432,
        database: uri.pathSegments.first,
        username: Uri.decodeComponent(info.first),
        password: info.length > 1 ? Uri.decodeComponent(info[1]) : password,
      ),
    ],
        settings: PoolSettings(
          maxConnectionCount: 4,
          sslMode: uri.queryParameters['sslmode'] == 'require' ? SslMode.require : SslMode.disable,
        ));
    // Beim Start scheitern, nicht erst bei der ersten Anfrage.
    // Fehlt das, wurde db/platform/selfhosted_details.sql noch nicht ausgeführt.
    await pool.execute('select 1 from srv.audit limit 0');
    return PostgresStore._(pool);
  }

  @override
  Future<void> close() => _pool.close();

  /// Führt [body] mit den Rechten des Benutzers (oder ohne Konto) aus.
  Future<T> _as<T>(String? user, Future<T> Function(TxSession tx) body) =>
      _pool.runTx((tx) async {
        await tx.execute('set local role ${user == null ? 'anon' : 'authenticated'}');
        if (user != null) {
          await tx.execute(Sql.named("select set_config('app.user_id', @user, true)"),
              parameters: {'user': user});
        }
        return body(tx);
      });

  static const _columns = '''
    select coalesce(m.client_id, m.id::text) as id, m.name, m.category,
      st_y(m.location::geometry) as lat, st_x(m.location::geometry) as lon,
      m.operator_id is not null as verified,
      (select s.value from public.statements s where s.machine_id = m.id
         and s.kind = 'description' and s.hidden_at is null
         order by s.created_at desc limit 1) as description,
      (select s.value from public.statements s where s.machine_id = m.id
         and s.kind = 'opening_hours' and s.hidden_at is null
         order by s.created_at desc limit 1) as hours
    from public.machines m
    where m.status = 'active'
  ''';

  Map<String, dynamic> _machine(ResultRow row) {
    final m = row.toColumnMap();
    return {
      'id': m['id'],
      'name': m['name'],
      'category': m['category'],
      'lat': m['lat'],
      'lon': m['lon'],
      'source': 'user',
      'description': m['description'] ?? '',
      'hours': m['hours'],
      'verified': m['verified'],
    };
  }

  @override
  Future<List<Map<String, dynamic>>> list(List<double>? box) => _as(null, (tx) async {
        final area = box == null
            ? ''
            : ' and m.location::geometry && st_makeenvelope(cast(@w as float8), '
                'cast(@s as float8), cast(@e as float8), cast(@n as float8), 4326)';
        final rows = await tx.execute(
            Sql.named('$_columns$area order by m.created_at desc limit 5000'),
            parameters: box == null ? null : {'s': box[0], 'w': box[1], 'n': box[2], 'e': box[3]});
        return rows.map(_machine).toList();
      });

  @override
  Future<(Map<String, dynamic>, bool)> add(Map<String, dynamic> machine, String? user) {
    final clientId = machine['id'] as String;
    if (_uuid.hasMatch(clientId)) throw Rejected(400, 'id ist ungültig.');
    return _as(user, (tx) async {
      final inserted = await tx.execute(
          Sql.named('insert into public.machines (name, category, location, created_by, client_id) '
              'values (@name, @category, st_setsrid(st_makepoint(cast(@lon as float8), '
              'cast(@lat as float8)), 4326)::geography, cast(cast(@user as text) as uuid), @client) '
              'on conflict (client_id) do nothing returning id::text'),
          parameters: {
            'name': machine['name'],
            'category': machine['category'],
            'lat': machine['lat'],
            'lon': machine['lon'],
            'user': user,
            'client': clientId,
          });
      if (inserted.isEmpty) return (machine, false);
      for (final (kind, value) in [
        ('description', machine['description'] as String? ?? ''),
        ('opening_hours', machine['hours'] as String? ?? ''),
      ]) {
        if (value.isEmpty) continue;
        await tx.execute(
            Sql.named('insert into public.statements (machine_id, kind, value, created_by) '
                'values (cast(cast(@machine as text) as uuid), '
                'cast(cast(@kind as text) as public.statement_kind), @value, '
                'cast(cast(@user as text) as uuid))'),
            parameters: {
              'machine': inserted.first[0],
              'kind': kind,
              'value': value,
              'user': user,
            });
      }
      return (machine, true);
    });
  }

  @override
  Future<bool> report(String machineId, String text, String? user) => _as(user, (tx) async {
        final found = await tx.execute(
            Sql.named('select id::text from public.machines where status = \'active\' '
                'and (id::text = @id or client_id = @id) limit 1'),
            parameters: {'id': machineId});
        if (found.isEmpty) return false;
        await tx.execute(
            Sql.named('insert into public.machine_reports (machine_id, user_id, kind, note) '
                'values (cast(cast(@machine as text) as uuid), '
                'cast(cast(@user as text) as uuid), \'other\', @note) on conflict do nothing'),
            parameters: {'machine': found.first[0], 'user': user, 'note': text});
        return true;
      });

  // Konten: nur über die Funktionen aus db/platform, ohne Rollenwechsel.

  @override
  Future<String?> register(String email, String passwordHash) async {
    try {
      final rows = await _pool.execute(Sql.named('select app.register(@email, @hash)::text'),
          parameters: {'email': email, 'hash': passwordHash});
      return rows.first[0] as String;
    } on ServerException catch (e) {
      if (e.code == '23505') return null;
      rethrow;
    }
  }

  @override
  Future<(String, String)?> credentials(String email) async {
    final rows = await _pool.execute(
        Sql.named('select user_id::text, password_hash from app.credentials(@email)'),
        parameters: {'email': email});
    return rows.isEmpty ? null : (rows.first[0] as String, rows.first[1] as String);
  }

  @override
  Future<void> startSession(String user, String tokenHash) async {
    await _pool.execute(
        Sql.named('select app.start_session(cast(cast(@user as text) as uuid), @hash)'),
        parameters: {'user': user, 'hash': tokenHash});
  }

  @override
  Future<String?> sessionUser(String tokenHash) async {
    final rows = await _pool.execute(Sql.named('select app.session_user_id(@hash)::text'),
        parameters: {'hash': tokenHash});
    return rows.first[0] as String?;
  }

  @override
  Future<void> endSession(String tokenHash) async {
    await _pool.execute(Sql.named('select app.end_session(@hash)'),
        parameters: {'hash': tokenHash});
  }

  @override
  Future<String?> passwordHash(String user) async {
    final rows = await _pool.execute(
        Sql.named('select app.password_hash(cast(cast(@user as text) as uuid))'),
        parameters: {'user': user});
    return rows.first[0] as String?;
  }

  @override
  Future<void> setPassword(String user, String passwordHash) async {
    await _pool.execute(
        Sql.named('select app.set_password(cast(cast(@user as text) as uuid), @hash)'),
        parameters: {'user': user, 'hash': passwordHash});
    await _pool.execute(
        Sql.named('update srv.dev_devices set token_hash = null '
            'where user_id = cast(cast(@user as text) as uuid)'),
        parameters: {'user': user});
  }

  @override
  Future<void> deleteAccount(String user) async {
    await _pool.execute(Sql.named('select app.delete_account(cast(cast(@user as text) as uuid))'),
        parameters: {'user': user});
  }
}
