import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendifind_server/vendifind_server.dart';

import 'background.dart';
import 'demo_data.dart';
import 'models.dart';
import 'services.dart';

class Filter {
  Set<Category> categories = {};
  bool openOnly = false;
  bool verifiedOnly = false;
  String? payment;
  double? radiusKm;

  bool get active =>
      categories.isNotEmpty || openOnly || verifiedOnly || payment != null || radiusKm != null;
}

List<Machine> applyFilter(
  Iterable<Machine> machines,
  Filter f, {
  required LatLng reference,
  required DateTime now,
  required bool adult,
  Set<String> verified = const {},
}) {
  const distance = Distance();
  return machines.where((m) {
    if (m.category.adult && !adult) return false;
    if (f.categories.isNotEmpty && !f.categories.contains(m.category)) return false;
    if (f.openOnly && m.isOpen(now) != true) return false;
    if (f.verifiedOnly && !m.verified && !verified.contains(m.id)) return false;
    if (f.payment != null && !m.payments.contains(f.payment)) return false;
    final r = f.radiusKm;
    if (r != null && distance.as(LengthUnit.Meter, reference, m.position) > r * 1000) return false;
    return true;
  }).toList();
}

class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;

  final List<Machine> _demo = [];
  final Map<String, Machine> _osm = {};
  final List<Machine> _own = [];

  /// Einträge vom Server, nur im Arbeitsspeicher.
  final Map<String, Machine> _shared = {};
  String serverUrl = '';
  bool serverAccounts = false;
  String token = '';
  String accountEmail = '';
  bool serverDetails = false;
  String deviceId = '';
  VendifindServer? localServer;
  List<String> localAddresses = [];
  bool localServerInBackground = false;
  /// Kachel -> Zeitpunkt des Ladens.
  final Map<String, DateTime> _loadedCells = {};
  bool autoLoad = true;
  bool _showDemo = false;
  Set<String> _verified = {};
  /// Vom verbundenen Server vorgegebene Dienste, sonst die eingebauten.
  MapServices mapServices = MapServices();
  static const maxCached = 4000;
  static const maxCacheAge = Duration(days: 7);
  Set<String> favorites = {};
  Map<String, int> votes = {};
  Map<String, List<Product>> addedProducts = {};
  Map<String, String> reports = {};
  Map<String, DateTime> confirmations = {};
  final Filter filter = Filter();

  LatLng center = defaultCenter;
  LatLng? userPosition;

  bool adult = false;
  ThemeMode themeMode = ThemeMode.dark;
  bool materialYou = false;
  bool reduceAnimations = false;
  bool introSeen = false;

  /// Angemeldete Dev-Rechte, nur im Arbeitsspeicher.
  DevSession? dev;
  bool _demoPreorder = false;
  bool _demoAgeProof = false;
  bool _demoVision = false;
  bool _debugOverlay = false;
  bool _performanceOverlay = false;

  bool can(String right) => dev?.allows(right) ?? false;
  bool get devUnlocked => devRights.keys.any(can);

  // Gemerkte Schalter wirken nur, solange das Recht dazu besteht.
  bool get showDemo => _showDemo && can('test');
  bool get demoPreorder => _demoPreorder && can('demos');
  bool get demoAgeProof => _demoAgeProof && can('demos');
  bool get demoVision => _demoVision && can('demos');
  bool get debugOverlay => _debugOverlay && can('debug');
  bool get performanceOverlay => _performanceOverlay && can('debug');
  set debugOverlay(bool value) => _debugOverlay = value;
  set performanceOverlay(bool value) => _performanceOverlay = value;
  final List<String> errorLog = [];

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      _read();
    } catch (e) {
      logError('Gespeicherte Daten nicht lesbar: $e');
    }
    _resetDemo();
  }

  void _read() {
    adult = _prefs.getBool('adult') ?? false;
    themeMode = ThemeMode.values.byName(_prefs.getString('theme') ?? 'dark');
    materialYou = _prefs.getBool('materialYou') ?? false;
    reduceAnimations = _prefs.getBool('reduceAnimations') ?? false;
    introSeen = _prefs.getBool('introSeen') ?? false;
    serverUrl = _prefs.getString('serverUrl') ?? '';
    mapServices =
        MapServices(jsonDecode(_prefs.getString('mapServices') ?? '{}') as Map<String, dynamic>);
    token = _prefs.getString('token') ?? '';
    accountEmail = _prefs.getString('accountEmail') ?? '';
    serverAccounts = token.isNotEmpty;
    deviceId = _prefs.getString('deviceId') ?? '';
    autoLoad = _prefs.getBool('autoLoad') ?? true;
    _showDemo = _prefs.getBool('showDemo') ?? false;
    _demoPreorder = _prefs.getBool('demoPreorder') ?? false;
    _demoAgeProof = _prefs.getBool('demoAgeProof') ?? false;
    _demoVision = _prefs.getBool('demoVision') ?? false;
    favorites = (_prefs.getStringList('favorites') ?? []).toSet();
    final lat = _prefs.getDouble('lat');
    final lon = _prefs.getDouble('lon');
    if (lat != null && lon != null) center = LatLng(lat, lon);
    Map<String, dynamic> map(String key) =>
        jsonDecode(_prefs.getString(key) ?? '{}') as Map<String, dynamic>;
    votes = map('votes').map((k, v) => MapEntry(k, v as int));
    reports = map('reports').map((k, v) => MapEntry(k, v as String));
    confirmations = map('confirmations').map((k, v) => MapEntry(k, DateTime.parse(v as String)));
    addedProducts = map('addedProducts').map((k, v) =>
        MapEntry(k, (v as List).map((p) => Product.fromJson(p as Map<String, dynamic>)).toList()));
    _own.addAll((jsonDecode(_prefs.getString('own') ?? '[]') as List)
        .map((m) => Machine.fromJson(m as Map<String, dynamic>)));
    // Geladene OSM-Automaten merken, damit Favoriten einen Neustart überstehen.
    for (final m in jsonDecode(_prefs.getString('osmFavorites') ?? '[]') as List) {
      final machine = Machine.fromJson(m as Map<String, dynamic>);
      _osm[machine.id] = machine;
    }
    for (final m in jsonDecode(_prefs.getString('osmCache') ?? '[]') as List) {
      final machine = Machine.fromJson(m as Map<String, dynamic>);
      _osm[machine.id] = machine;
    }
    final cells = jsonDecode(_prefs.getString('osmCells') ?? '{}') as Map<String, dynamic>;
    cells.forEach((k, v) => _loadedCells[k] = DateTime.fromMillisecondsSinceEpoch(v as int));
  }

  void _resetDemo() {
    _demo
      ..clear()
      ..addAll(demoMachines(center));
  }

  List<Machine> get all {
    final own = {for (final m in _own) m.id};
    return [
      if (showDemo) ..._demo,
      ..._osm.values,
      ..._own,
      ..._shared.values.where((m) => !own.contains(m.id)),
    ];
  }

  void _setMapServices(Map<String, dynamic> data) {
    mapServices = MapServices(data);
    _prefs.setString('mapServices', jsonEncode(data));
  }

  void setServerUrl(String input) {
    final url = normalizeServerUrl(input);
    // Die Anmeldung gilt nur für den Server, bei dem sie entstanden ist.
    if (url != serverUrl) {
      _setAccount('', '');
      serverAccounts = false;
      serverDetails = false;
      _setMapServices({});
    }
    serverUrl = url;
    _shared.clear();
    _verified = {};
    _prefs.setString('serverUrl', serverUrl);
    notifyListeners();
  }

  /// Schickt eigene Einträge an den Server und holt alle zurück.
  Future<int> syncServer() async {
    final server = serverUrl;
    if (server.isEmpty) return 0;
    final info = await serverInfo(server);
    if (server != serverUrl) return 0;
    final accounts = info.accounts;
    serverAccounts = accounts;
    serverDetails = info.details;
    if (!accounts || token.isNotEmpty) {
      for (final m in List.of(_own)) {
        try {
          await uploadMachine(server, m, token);
        } on ServerError catch (e) {
          logError('Server: ${e.message}');
          // Anmeldung abgelaufen oder zu viele Einträge: nicht weiter senden.
          if (e.status == 401) _setAccount('', '');
          if (e.status == 401 || e.status == 429) break;
        }
      }
    }
    final list = await loadServerMachines(server);
    final verified = await verifiedMachines(server);
    final config = await loadServerConfig(server);
    // Wurde inzwischen ein anderer Server eingetragen, das Ergebnis verwerfen.
    if (server != serverUrl) return 0;
    _verified = verified;
    _setMapServices(config);
    _shared
      ..clear()
      ..addEntries(list.map((m) => MapEntry(m.id, m)));
    notifyListeners();
    return list.length;
  }

  /// Zugang für Preise, Fotos usw. null = kein Server, der das kann.
  DetailApi? get detailApi {
    if (serverUrl.isEmpty || !serverDetails) return null;
    return DetailApi(serverUrl,
        token: token,
        device: _ensureDeviceId,
        devToken: dev?.server == serverUrl ? dev!.token : '');
  }

  /// Ob Beiträge geteilt werden können (Konto vorhanden oder nicht nötig).
  bool get canShare => serverDetails && (!serverAccounts || token.isNotEmpty);

  /// Nach dem Anmelden: Favoriten von Gerät und Server zusammenführen.
  Future<void> _mergeFavorites() async {
    final api = detailApi;
    if (api == null || !canShare) return;
    final remote = await api.favorites();
    for (final id in favorites.where((f) => !remote.contains(f))) {
      await api.setFavorite(id, true);
    }
    favorites = {...favorites, ...remote};
    await _prefs.setStringList('favorites', favorites.toList());
    notifyListeners();
  }

  void _setAccount(String newToken, String email) {
    token = newToken;
    accountEmail = email;
    _prefs.setString('token', newToken);
    _prefs.setString('accountEmail', email);
  }

  Future<void> signIn(String email, String password, {required bool register}) async {
    final server = serverUrl;
    final result = await authenticate(server, email.trim(), password, register: register);
    if (server != serverUrl) return;
    _setAccount(result, email.trim());
    notifyListeners();
    try {
      await syncServer();
      await _mergeFavorites();
    } catch (e) {
      logError('Abgleich nach Anmeldung: $e');
    }
  }

  Future<void> signOut() async {
    final server = serverUrl, old = token;
    _setAccount('', '');
    notifyListeners();
    try {
      await endServerSession(server, old);
    } catch (e) {
      logError('Abmelden am Server: $e');
    }
  }

  Future<void> changeAccountPassword(String password, String newPassword) async {
    final server = serverUrl;
    final fresh = await changePassword(server, token, password, newPassword);
    if (server != serverUrl) return;
    _setAccount(fresh, accountEmail);
    notifyListeners();
  }

  Future<void> deleteAccount(String password) async {
    final server = serverUrl;
    await deleteServerAccount(server, token, password);
    if (server != serverUrl) return;
    _setAccount('', '');
    notifyListeners();
  }

  /// Abgleich im Hintergrund, Fehler landen nur im Protokoll.
  void syncQuietly() {
    unawaited(syncServer().then<void>((_) {}).catchError((Object e) => logError('Server: $e')));
  }

  Future<void> startLocalServer() async {
    if (localServer != null) return;
    final dir = await getApplicationSupportDirectory();
    // Anmeldung als Standard.
    final server = VendifindServer.withStore(SqliteAccountStore(File('${dir.path}/server.db')));
    server.shop = Shop(SimulatedMachine());
    // Wer hier startet, hat das Recht dazu; ein Testgerät soll gleich kaufen können.
    server.openShop = true;
    await server.start();
    localServer = server;
    localAddresses = await lanAddresses(server.port);
    localServerInBackground = await keepServerAlive(true);
    setServerUrl('http://127.0.0.1:${server.port}');
    syncQuietly();
  }

  Future<void> stopLocalServer() async {
    final server = localServer;
    if (server == null) return;
    localServer = null;
    localAddresses = [];
    if (serverUrl == 'http://127.0.0.1:${server.port}') setServerUrl('');
    await server.stop();
    await keepServerAlive(false);
    notifyListeners();
  }

  List<Machine> get visible => applyFilter(all, filter,
      reference: userPosition ?? center,
      now: DateTime.now(),
      adult: adult,
      verified: _verified);

  List<Machine> get favoriteMachines => all.where((m) => favorites.contains(m.id)).toList();

  List<Product> productsOf(Machine m) => [...m.products, ...?addedProducts[m.id]];

  double? distanceTo(Machine m) => userPosition == null
      ? null
      : const Distance().as(LengthUnit.Meter, userPosition!, m.position);

  void changed() => notifyListeners();

  void _saveJson(String key, Object value) => _prefs.setString(key, jsonEncode(value));

  void _saveOsmFavorites() => _saveJson('osmFavorites',
      _osm.values.where((m) => favorites.contains(m.id)).map((m) => m.toJson()).toList());

  void toggleFavorite(String id) {
    if (!favorites.remove(id)) favorites.add(id);
    _prefs.setStringList('favorites', favorites.toList());
    _saveOsmFavorites();
    notifyListeners();
    final api = detailApi;
    if (api != null && canShare) {
      unawaited(api
          .setFavorite(id, favorites.contains(id))
          .catchError((Object e) => logError('Favorit nicht gesendet: $e')));
    }
  }

  void confirmAdult() {
    adult = true;
    _prefs.setBool('adult', true);
    notifyListeners();
  }

  void revokeAdult() {
    adult = false;
    filter.categories.removeWhere((c) => c.adult);
    _prefs.setBool('adult', false);
    notifyListeners();
  }

  /// Eine Stimme pro Angabe und Gerät. Erneutes Antippen nimmt sie zurück.
  void vote(String key, int value) {
    if (votes[key] == value) {
      votes.remove(key);
    } else {
      votes[key] = value;
    }
    _saveJson('votes', votes);
    notifyListeners();
  }

  void addProduct(String machineId, Product product) {
    (addedProducts[machineId] ??= []).add(product);
    _saveJson('addedProducts',
        addedProducts.map((k, v) => MapEntry(k, v.map((p) => p.toJson()).toList())));
    notifyListeners();
  }

  void report(String machineId, String? text) {
    if (text == null) {
      reports.remove(machineId);
    } else {
      reports[machineId] = text;
      final shared = _shared.containsKey(machineId) || _own.any((m) => m.id == machineId);
      if (serverUrl.isNotEmpty && shared) {
        unawaited(uploadReport(serverUrl, machineId, text, token)
            .catchError((Object e) => logError('Meldung nicht gesendet: $e')));
      }
    }
    _saveJson('reports', reports);
    notifyListeners();
  }

  void confirm(String machineId) {
    confirmations[machineId] = DateTime.now();
    reports.remove(machineId);
    _saveJson('confirmations', confirmations.map((k, v) => MapEntry(k, v.toIso8601String())));
    _saveJson('reports', reports);
    notifyListeners();
  }

  void addOwnMachine(Machine m) {
    _own.add(m);
    _saveJson('own', _own.map((e) => e.toJson()).toList());
    notifyListeners();
    if (serverUrl.isNotEmpty) syncQuietly();
  }

  /// Kacheln, die noch nie oder vor zu langer Zeit geladen wurden.
  List<String> staleCells(List<String> cells, DateTime now) => cells.where((c) {
        final loaded = _loadedCells[c];
        return loaded == null || now.difference(loaded) > maxCacheAge;
      }).toList();

  /// Übernimmt Treffer und merkt sie auf dem Gerät. Wird der Speicher zu voll,
  /// fliegen die am weitesten von [near] entfernten Einträge raus (nie Favoriten).
  int storeOsm(List<Machine> machines,
      {required List<String> cells, required LatLng near, required DateTime now}) {
    var added = 0;
    for (final m in machines) {
      if (!_osm.containsKey(m.id)) added++;
      _osm[m.id] = m;
    }
    if (machines.length < osmLimit) {
      for (final c in cells) {
        _loadedCells[c] = now;
      }
    }
    if (_osm.length > maxCached) {
      const distance = Distance();
      final removable = _osm.values.where((m) => !favorites.contains(m.id)).toList()
        ..sort((a, b) => distance(near, b.position).compareTo(distance(near, a.position)));
      for (final m in removable.take(_osm.length - maxCached)) {
        _osm.remove(m.id);
        _loadedCells.remove(osmCellOf(m.position));
      }
    }
    _saveJson('osmCache', _osm.values.map((m) => m.toJson()).toList());
    _saveJson('osmCells', _loadedCells.map((k, v) => MapEntry(k, v.millisecondsSinceEpoch)));
    notifyListeners();
    return added;
  }

  void setUserPosition(LatLng p) {
    userPosition = p;
    notifyListeners();
  }

  void moveDemoData(LatLng p) {
    _showDemo = true;
    _prefs.setBool('showDemo', true);
    center = p;
    _prefs.setDouble('lat', p.latitude);
    _prefs.setDouble('lon', p.longitude);
    _resetDemo();
    notifyListeners();
  }

  void setTheme(ThemeMode mode) {
    themeMode = mode;
    _prefs.setString('theme', mode.name);
    notifyListeners();
  }

  void setFlag(String key, bool value) {
    switch (key) {
      case 'materialYou':
        materialYou = value;
      case 'reduceAnimations':
        reduceAnimations = value;
      case 'introSeen':
        introSeen = value;
      case 'autoLoad':
        autoLoad = value;
      case 'showDemo':
        _showDemo = value;
      case 'demoPreorder':
        _demoPreorder = value;
      case 'demoAgeProof':
        _demoAgeProof = value;
      case 'demoVision':
        _demoVision = value;
    }
    _prefs.setBool(key, value);
    notifyListeners();
  }

  /// Zufällige Kennung dieser Installation.
  String get _ensureDeviceId {
    if (deviceId.isEmpty) {
      final random = Random.secure();
      deviceId = List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join();
      _prefs.setString('deviceId', deviceId);
    }
    return deviceId;
  }

  Future<void> signInDev(String email, String password) async {
    final name = 'Gerät ${_ensureDeviceId.substring(0, 6)}';
    dev = await devSignIn(serverUrl, email.trim(), password, _ensureDeviceId, name);
    notifyListeners();
  }

  /// Holt die aktuellen Rechte. Ist der Server nicht erreichbar, bleibt alles, wie es war.
  Future<void> refreshDevRights() async {
    final session = dev;
    if (session == null) return;
    try {
      final fresh = await refreshDev(session);
      if (dev == session) dev = fresh;
    } on ServerError catch (e) {
      if (e.status == 401 && dev == session) dev = null;
    } catch (e) {
      logError('Dev-Rechte nicht geprüft: $e');
    }
    if (!can('server')) await stopLocalServer();
    notifyListeners();
  }

  /// Meldet vom Dev-Bereich ab; Demos und Anzeigen sind damit aus.
  Future<void> lockDev() async {
    dev = null;
    _debugOverlay = false;
    _performanceOverlay = false;
    await stopLocalServer();
    notifyListeners();
  }

  void logError(String message) {
    errorLog.add('${DateTime.now().toIso8601String()}  $message');
    if (errorLog.length > 100) errorLog.removeAt(0);
  }

  Future<void> clearData() async {
    await stopLocalServer();
    serverUrl = '';
    token = '';
    accountEmail = '';
    serverAccounts = false;
    serverDetails = false;
    deviceId = '';
    _shared.clear();
    await _prefs.clear();
    favorites = {};
    votes = {};
    addedProducts = {};
    reports = {};
    confirmations = {};
    _own.clear();
    _osm.clear();
    _loadedCells.clear();
    autoLoad = true;
    _showDemo = false;
    _verified = {};
    dev = null;
    mapServices = MapServices();
    adult = false;
    center = defaultCenter;
    themeMode = ThemeMode.dark;
    materialYou = false;
    reduceAnimations = false;
    introSeen = false;
    _demoPreorder = false;
    _demoAgeProof = false;
    _demoVision = false;
    filter
      ..categories = {}
      ..openOnly = false
      ..verifiedOnly = false
      ..payment = null
      ..radiusKm = null;
    _resetDemo();
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
