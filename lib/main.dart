import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';

import 'design.dart';
import 'screens/map_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/search_screen.dart';
import 'screens/favorites_screen.dart';
import 'state.dart';
import 'vendi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    state.logError(details.exceptionAsString());
    previous?.call(details);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    state.logError(error.toString());
    return false;
  };
  state.syncQuietly();
  runApp(AppScope(state: state, child: const VendifindApp()));
}

ThemeData buildTheme(Brightness brightness, ColorScheme? dynamicScheme) {
  final dark = brightness == Brightness.dark;
  final scheme = dynamicScheme ??
      ColorScheme.fromSeed(seedColor: mint, brightness: brightness).copyWith(
        primary: dark ? mint : const Color(0xFF00735A),
        onPrimary: dark ? const Color(0xFF06231B) : const Color(0xFFFFFFFF),
        surface: dark ? const Color(0xFF121214) : const Color(0xFFF6F6F7),
        onSurface: dark ? const Color(0xFFF2F2F2) : const Color(0xFF17181A),
        secondaryContainer: dark ? const Color(0xFF1F4A3D) : const Color(0xFFC6F3E3),
        onSecondaryContainer: dark ? const Color(0xFFF2F2F2) : const Color(0xFF06231B),
      );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: dynamicScheme != null
          ? scheme.surfaceContainerHigh
          : (dark ? const Color(0xFF1C1D1F) : const Color(0xFFFFFFFF)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

class VendifindApp extends StatelessWidget {
  const VendifindApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return DynamicColorBuilder(
      builder: (light, dark) => MaterialApp(
        title: 'Vendifind',
        debugShowCheckedModeBanner: false,
        showPerformanceOverlay: state.performanceOverlay,
        themeMode: state.themeMode,
        theme: buildTheme(Brightness.light, state.materialYou ? light : null),
        darkTheme: buildTheme(Brightness.dark, state.materialYou ? dark : null),
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
                disableAnimations: media.disableAnimations || state.reduceAnimations),
            child: child!,
          );
        },
        home: state.introSeen ? const Home() : const IntroScreen(),
      ),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _index = 0;

  void _showMap() => setState(() => _index = 0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          // Das Leuchten läuft nur, solange die Karte zu sehen ist.
          TickerMode(enabled: _index == 0, child: const MapScreen()),
          TickerMode(enabled: _index == 1, child: SearchScreen(onShowMap: _showMap)),
          TickerMode(enabled: _index == 2, child: const FavoritesScreen()),
          TickerMode(enabled: _index == 3, child: const ProfileScreen()),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Karte'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Suche'),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Favoriten'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
