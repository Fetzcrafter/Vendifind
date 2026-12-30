import 'package:flutter/material.dart';

import '../design.dart';
import '../mascot.dart';
import '../services.dart';
import '../state.dart';
import '../widgets.dart';
import 'dev_screen.dart';
import 'help_screen.dart';
import 'intro_screen.dart';

const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.1.0-lokal');

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _taps = 0;
  DateTime _lastTap = DateTime(0);
  int _running = 0;

  /// Zeigt oben den Ladebalken, solange [action] läuft.
  Future<T> _busy<T>(Future<T> Function() action) async {
    setState(() => _running++);
    try {
      return await action();
    } finally {
      if (mounted) setState(() => _running--);
    }
  }

  Future<void> _versionTapped() async {
    final now = DateTime.now();
    _taps = now.difference(_lastTap) < const Duration(seconds: 2) ? _taps + 1 : 1;
    _lastTap = now;
    if (_taps < 7) return;
    _taps = 0;
    final state = AppScope.of(context);
    if (!state.devUnlocked) {
      final ok = await showDialog<bool>(context: context, builder: (_) => const DevPasswordDialog());
      if (ok != true) return;
    }
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const DevScreen()));
  }

  Future<void> _moveDemo() async {
    final state = AppScope.of(context);
    try {
      final p = await _busy(currentPosition);
      state.setUserPosition(p);
      state.moveDemoData(p);
      mapTarget.value = p;
      if (mounted) showMessage(context, 'Beispielautomaten liegen jetzt um deinen Standort.');
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    }
  }

  Future<void> _editServer() async {
    final state = AppScope.of(context);
    var input = state.serverUrl;
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Server-Adresse'),
        content: TextFormField(
          initialValue: input,
          keyboardType: TextInputType.url,
          autocorrect: false,
          onChanged: (v) => input = v,
          decoration: const InputDecoration(
              hintText: '192.168.0.5:8080',
              helperText: 'Deine eingetragenen Automaten und neue Meldungen\n'
                  'werden an diesen Server gesendet. Leer = keiner.',
              helperMaxLines: 3),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, input), child: const Text('Speichern')),
        ],
      ),
    );
    if (url == null || !mounted) return;
    state.setServerUrl(url);
    if (state.serverUrl.isNotEmpty) await _sync();
  }

  Future<void> _signIn() async {
    final state = AppScope.of(context);
    if (!isSafeForPassword(state.serverUrl)) {
      showMessage(context, 'Über das Internet nur mit https:// anmelden.');
      return;
    }
    var email = '';
    var password = '';
    final register = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konto auf deinem Server'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                onChanged: (v) => email = v,
                decoration: const InputDecoration(labelText: 'E-Mail')),
            TextField(
                obscureText: true,
                onChanged: (v) => password = v,
                decoration: const InputDecoration(
                    labelText: 'Passwort', helperText: 'Mindestens 10 Zeichen')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Registrieren')),
          FilledButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Anmelden')),
        ],
      ),
    );
    if (register == null || !mounted) return;
    try {
      await _busy(() => state.signIn(email, password, register: register));
      if (mounted) showMessage(context, 'Angemeldet.');
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, e is ServerError ? e.message : errorText(e));
    }
  }

  Future<void> _manageAccount() async {
    final state = AppScope.of(context);
    if (!isSafeForPassword(state.serverUrl)) {
      showMessage(context, 'Über das Internet nur mit https:// möglich.');
      return;
    }
    var password = '';
    var next = '';
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konto verwalten'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                obscureText: true,
                onChanged: (v) => password = v,
                decoration: const InputDecoration(labelText: 'Aktuelles Passwort')),
            TextField(
                obscureText: true,
                onChanged: (v) => next = v,
                decoration: const InputDecoration(
                    labelText: 'Neues Passwort', helperText: 'Mindestens 10 Zeichen')),
            const SizedBox(height: 12),
            const Text('Beim Löschen verschwinden Konto, Favoriten am Server, Stimmen und '
                'eigene Fotos. Eingetragene Automaten und Preise bleiben ohne deinen Namen.'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Konto löschen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Passwort ändern')),
        ],
      ),
    );
    if (delete == null || !mounted) return;
    try {
      await _busy(() => delete
          ? state.deleteAccount(password)
          : state.changeAccountPassword(password, next));
      if (mounted) showMessage(context, delete ? 'Konto gelöscht.' : 'Passwort geändert.');
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, e is ServerError ? e.message : errorText(e));
    }
  }

  Future<void> _sync() async {
    final state = AppScope.of(context);
    try {
      final count = await _busy(state.syncServer);
      if (mounted) showMessage(context, 'Abgeglichen: $count Einträge auf dem Server.');
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    }
  }

  Future<void> _toggleServer(bool on) async {
    final state = AppScope.of(context);
    try {
      await _busy(() => on ? state.startLocalServer() : state.stopLocalServer());
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    Widget title(String text) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 4),
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        );

    return SafeArea(
      child: Column(
        children: [
          LoadingBar(busy: _running > 0),
          Expanded(child: _content(context, state, title)),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, AppState state, Widget Function(String) title) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Profil', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          const VendiSays('Schön, dass du da bist! Wenn du nicht weiterkommst, frag mich.',
              mood: Mood.wave),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute<void>(builder: (_) => const HelpScreen())),
                icon: const Icon(Icons.help_outline),
                label: const Text('Frag Vendi'),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (context) =>
                            IntroScreen(onDone: () => Navigator.pop(context)))),
                child: const Text('Begrüßung ansehen'),
              ),
            ],
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.science_outlined),
              title: Text('Testversion'),
              subtitle: Text('Suchen geht ohne Konto. Deine Eingaben bleiben auf diesem Gerät, '
                  'außer du verbindest unten einen Server und meldest dich dort an.'),
            ),
          ),
          title('Darstellung'),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dunkel')),
              ButtonSegment(value: ThemeMode.light, label: Text('Hell')),
            ],
            selected: {state.themeMode},
            onSelectionChanged: (s) => state.setTheme(s.first),
          ),
          SwitchListTile(
            title: const Text('Systemfarben (Material You)'),
            subtitle: const Text('Ab Android 12'),
            value: state.materialYou,
            onChanged: (v) => state.setFlag('materialYou', v),
          ),
          SwitchListTile(
            title: const Text('Animationen reduzieren'),
            value: state.reduceAnimations,
            onChanged: (v) => state.setFlag('reduceAnimations', v),
          ),
          title('Daten'),
          SwitchListTile(
            title: const Text('Automaten automatisch laden'),
            subtitle: const Text('Aus OpenStreetMap, beim Verschieben der Karte'),
            value: state.autoLoad,
            onChanged: (v) => state.setFlag('autoLoad', v),
          ),
          title('Server (Test)'),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server-Adresse'),
            subtitle: Text(state.serverUrl.isEmpty ? 'Kein Server verbunden' : state.serverUrl),
            onTap: _editServer,
          ),
          SwitchListTile(
            title: const Text('Server auf diesem Handy starten'),
            subtitle: Text(state.localServer == null
                ? 'Für andere Geräte im selben WLAN. Mit Konto.'
                : '${state.localServerInBackground ? 'Läuft auch im Hintergrund.' : 'Nur solange die App offen ist.'}'
                    '\n${state.localAddresses.isEmpty ? 'Kein WLAN gefunden.' : state.localAddresses.join('\n')}'),
            value: state.localServer != null,
            onChanged: _toggleServer,
          ),
          if (state.serverUrl.isNotEmpty && state.serverAccounts)
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(state.token.isEmpty ? 'Anmelden oder registrieren' : 'Abmelden'),
              subtitle: state.token.isEmpty ? null : Text(state.accountEmail),
              onTap: state.token.isEmpty ? _signIn : state.signOut,
            ),
          if (state.serverUrl.isNotEmpty && state.serverAccounts && state.token.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.manage_accounts_outlined),
              title: const Text('Konto verwalten'),
              subtitle: const Text('Passwort ändern oder Konto löschen'),
              onTap: _manageAccount,
            ),
          if (state.serverUrl.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.sync),
              title: const Text('Jetzt abgleichen'),
              onTap: _sync,
            ),
          title('Testen'),
          SwitchListTile(
            title: const Text('Beispielautomaten anzeigen'),
            subtitle: const Text('Erfunden, sie existieren nicht'),
            value: state.showDemo,
            onChanged: (v) => state.setFlag('showDemo', v),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: const Text('Beispielautomaten zu mir holen'),
            subtitle: const Text('Setzt die erfundenen Automaten um deinen Standort'),
            onTap: _moveDemo,
          ),
          if (state.adult)
            ListTile(
              leading: const Icon(Icons.no_adult_content),
              title: const Text('18+-Bestätigung zurücknehmen'),
              onTap: state.revokeAdult,
            ),
          title('Über'),
          const ListTile(
            title: Text('Datenschutz (Testversion)'),
            subtitle: Text('Kein Tracking. Kartenbilder, Adresssuche und '
                'das Laden der Automaten fragen Server von OpenStreetMap und Overpass an; '
                'dabei sehen diese deine IP-Adresse und den gesuchten Bereich. Ein verbundener '
                'Server erhält deine eingetragenen Automaten und Meldungen (unverschlüsselt bei http).'),
          ),
          ListTile(
            title: const Text('Version'),
            subtitle: const Text(appVersion),
            onTap: _versionTapped,
          ),
        ],
      );
  }
}
