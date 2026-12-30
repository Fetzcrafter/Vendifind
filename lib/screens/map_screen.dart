import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../design.dart';
import '../mascot.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import '../widgets.dart';
import 'detail_screen.dart';
import 'help_screen.dart';
import 'suggest_screen.dart';

class Cluster {
  Cluster(this.machines);
  final List<Machine> machines;

  LatLng get center => LatLng(
        machines.map((m) => m.position.latitude).reduce((a, b) => a + b) / machines.length,
        machines.map((m) => m.position.longitude).reduce((a, b) => a + b) / machines.length,
      );
}

/// Fasst Marker in einem Raster zusammen, das mit dem Zoom feiner wird.
List<Cluster> clusterMachines(List<Machine> machines, double zoom) {
  if (zoom >= 15) return [for (final m in machines) Cluster([m])];
  final cell = 60 * 360 / (256 * pow(2, zoom));
  final grid = <String, List<Machine>>{};
  for (final m in machines) {
    final key = '${(m.position.latitude / cell).floor()}:${(m.position.longitude / cell).floor()}';
    (grid[key] ??= []).add(m);
  }
  return [for (final list in grid.values) Cluster(list)];
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with SingleTickerProviderStateMixin {
  late final _glow =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  final _map = MapController();
  double _zoom = 14;
  String? _selectedId;
  bool _loading = false;
  Timer? _debounce;
  DateTime _blockedUntil = DateTime(0);
  bool _tooFar = false;

  @override
  void initState() {
    super.initState();
    mapTarget.addListener(_onTarget);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    mapTarget.removeListener(_onTarget);
    _map.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _onTarget() {
    final target = mapTarget.value;
    if (target == null) return;
    _moveTo(target, 15);
  }

  void _moveTo(LatLng target, double zoom) {
    _map.move(target, zoom);
    setState(() => _zoom = zoom);
    _scheduleLoad();
  }

  /// Lädt erst, wenn die Karte kurz stillsteht.
  void _scheduleLoad() {
    _debounce?.cancel();
    if (!AppScope.of(context).autoLoad) return;
    _debounce = Timer(const Duration(milliseconds: 1200), () => _loadOsm());
  }

  Future<void> _locate() async {
    final state = AppScope.of(context);
    try {
      final p = await currentPosition();
      if (!mounted) return;
      state.setUserPosition(p);
      _moveTo(p, 15);
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    }
  }

  /// [force] lädt den Ausschnitt neu, auch wenn er schon gespeichert ist.
  Future<void> _loadOsm({bool force = false}) async {
    if (!mounted || _loading) return;
    final state = AppScope.of(context);
    final now = DateTime.now();
    if (!force && now.isBefore(_blockedUntil)) return;
    final camera = _map.camera;
    final view = camera.visibleBounds;
    final visible = osmCells(view.south, view.west, view.north, view.east);
    final tooFar = camera.zoom < 12 || visible.length > 40;
    if (tooFar != _tooFar) setState(() => _tooFar = tooFar);
    if (tooFar) return;
    final cells = force ? visible : state.staleCells(visible, now);
    if (cells.isEmpty) return;

    setState(() => _loading = true);
    var ok = false;
    try {
      final (south, west, north, east) = osmBounds(cells);
      final list = await loadOsmMachines(south, west, north, east);
      // Auch die Kacheln dazwischen sind jetzt geladen.
      state.storeOsm(list,
          cells: osmCells(south + osmCell / 2, west + osmCell / 2, north - osmCell / 2,
              east - osmCell / 2),
          near: camera.center,
          now: now);
      ok = true;
      if (force && mounted) showMessage(context, '${list.length} Orte aus OpenStreetMap geladen.');
    } catch (e) {
      state.logError(errorText(e));
      // Den öffentlichen Server nach Fehlern eine Minute in Ruhe lassen.
      _blockedUntil = DateTime.now().add(const Duration(minutes: 1));
      if (mounted) showMessage(context, errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    // Wurde während des Ladens weitergeschoben, den neuen Ausschnitt nachholen.
    if (ok && !force && mounted) _scheduleLoad();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final still = MediaQuery.of(context).disableAnimations;
    if (still) {
      _glow
        ..stop()
        ..value = 0.5;
    } else if (!_glow.isAnimating) {
      _glow.repeat(reverse: true);
    }
    final machines = state.visible;
    final selected = machines.where((m) => m.id == _selectedId).firstOrNull;
    final clusters = clusterMachines(machines, _zoom);

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: state.center,
            initialZoom: 14,
            minZoom: 3,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onTap: (_, __) => setState(() => _selectedId = null),
            onMapReady: _scheduleLoad,
            onPositionChanged: (camera, _) {
              _scheduleLoad();
              if ((camera.zoom - _zoom).abs() >= 0.5) setState(() => _zoom = camera.zoom);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'de.fetzcrafter.vendifind',
              tileBuilder: Theme.of(context).brightness == Brightness.dark
                  ? darkModeTileBuilder
                  : null,
            ),
            MarkerLayer(
              markers: [
                if (state.userPosition != null)
                  Marker(
                    point: state.userPosition!,
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                    ),
                  ),
                for (final c in clusters) _marker(c, state),
              ],
            ),
            const SimpleAttributionWidget(source: Text('OpenStreetMap-Mitwirkende')),
          ],
        ),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              const CategoryChips(scroll: true),
              LoadingBar(busy: _loading),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _loading ? null : () => _loadOsm(force: true),
                      icon: _loading
                          ? const VendLoader(size: 20)
                          : const Icon(Icons.download_outlined),
                      label: Text(_loading
                          ? 'Lädt …'
                          : _tooFar
                              ? 'Näher heranzoomen'
                              : 'Neu laden'),
                    ),
                  ],
                ),
              ),
              if (state.debugOverlay)
                Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Zoom ${_zoom.toStringAsFixed(1)} · sichtbar nach Filter ${machines.length} · '
                    'Marker ${clusters.length} · gesamt ${state.all.length}',
                    style: const TextStyle(color: Colors.greenAccent, fontSize: 12),
                  ),
                ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Tooltip(
                      message: 'Frag Vendi',
                      child: InkResponse(
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute<void>(builder: (_) => const HelpScreen())),
                        child: const Vendi(size: 52),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'locate',
                      tooltip: 'Mein Standort',
                      onPressed: _locate,
                      child: const Icon(Icons.my_location),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.small(
                      heroTag: 'add',
                      tooltip: 'Automat vorschlagen',
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => SuggestScreen(start: _map.camera.center))),
                      child: const Icon(Icons.add_location_alt_outlined),
                    ),
                    if (selected != null) ...[
                      const SizedBox(height: 8),
                      MachineTile(
                        machine: selected,
                        onTap: () => openMachine(context, selected),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Marker _marker(Cluster c, AppState state) {
    if (c.machines.length > 1) {
      return Marker(
        point: c.center,
        width: 48,
        height: 48,
        child: GestureDetector(
          onTap: () => _moveTo(c.center, min(_zoom + 2, 19)),
          child: ClusterRing(machines: c.machines),
        ),
      );
    }
    final m = c.machines.single;
    final selected = m.id == _selectedId;
    final open = state.reports.containsKey(m.id) ? null : m.isOpen(DateTime.now());
    return Marker(
      point: m.position,
      width: 56,
      height: 64,
      child: Semantics(
        button: true,
        label: m.name,
        child: GestureDetector(
          onTap: () => setState(() => _selectedId = m.id),
          child: Center(
            child: AnimatedScale(
              scale: selected ? 1.25 : 1,
              duration: MediaQuery.of(context).disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              child: RepaintBoundary(
                child: MachinePin(
                    category: m.category, open: open, selected: selected, glow: _glow),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
