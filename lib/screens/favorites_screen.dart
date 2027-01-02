import 'package:flutter/material.dart';

import '../state.dart';
import '../widgets.dart';
import 'detail_screen.dart';
import '../vendi.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final list = state.favoriteMachines;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PageHeader('Favoriten', page: 'favorites'),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const VendiNote(
                'Noch ist es leer hier. Tippe in einem Automatenprofil auf das Herz.',
                mood: Mood.sleepy, size: 130),
          for (final m in list)
            MachineTile(
              machine: m,
              onTap: () => openMachine(context, m),
              trailing: IconButton(
                tooltip: 'Aus Favoriten entfernen',
                icon: const Icon(Icons.favorite),
                onPressed: () => state.toggleFavorite(m.id),
              ),
            ),
        ],
      ),
    );
  }
}
