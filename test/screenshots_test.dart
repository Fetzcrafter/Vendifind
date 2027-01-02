// Bildschirmfotos für die Sichtprüfung. Läuft nur mit SCREENSHOTS=1:
// SCREENSHOTS=1 flutter test --update-goldens test/screenshots_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendifind/art.dart';
import 'package:vendifind/demo_data.dart';
import 'package:vendifind/main.dart';
import 'package:vendifind/models.dart';
import 'package:vendifind/screens/detail_screen.dart';
import 'package:vendifind/screens/favorites_screen.dart';
import 'package:vendifind/screens/profile_screen.dart';
import 'package:vendifind/screens/search_screen.dart';
import 'package:vendifind/screens/vision_screen.dart';
import 'package:vendifind/state.dart';
import 'package:vendifind/vendi.dart';

Future<void> _fonts() async {
  final root = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  for (final (family, files) in [
    ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']),
    ('MaterialIcons', ['MaterialIcons-Regular.otf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('$root/$f').readAsBytesSync())));
    }
    await loader.load();
  }
}

void main() {
  final enabled = Platform.environment['SCREENSHOTS'] == '1';

  final screens = <String, Widget Function()>{
    'einfuehrung': () => const IntroScreen(),
    'suche': () => Scaffold(body: SearchScreen(onShowMap: () {})),
    'favoriten_leer': () => const Scaffold(body: FavoritesScreen()),
    'profil': () => const Scaffold(body: ProfileScreen()),
    'automat': () => DetailScreen(machine: demoMachines(defaultCenter).first),
    'vision': () => const VisionScreen(),
    'zeichnungen': () => Scaffold(
          body: Center(
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in Category.values)
                  ProductArt(name: '', category: c, size: 72),
                for (final n in ['Wasser', 'Kaffee', 'Schokoriegel', 'Chips', 'Eier', 'Milch', 'Brot'])
                  ProductArt(name: n, category: Category.food, size: 72),
                for (final m in Mood.values) Vendi(size: 100, mood: m),
                const MachineScene(category: Category.drinks, open: true),
                const MachineScene(category: Category.snack, open: false),
              ],
            ),
          ),
        ),
  };

  for (final entry in screens.entries) {
    testWidgets('Bildschirmfoto ${entry.key}', (tester) async {
      await tester.runAsync(_fonts);
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'autoLoad': false});
      final state = AppState();
      await state.load();
      await tester.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.dark, null),
          home: entry.value(),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${entry.key}.png'));
    }, skip: !enabled);
  }
}
