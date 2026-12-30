import 'package:flutter/material.dart';

import '../mascot.dart';
import '../state.dart';
import '../widgets.dart';
import 'detail_screen.dart';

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
          Text('Favoriten', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          if (list.isEmpty)
            const EmptyState(
              title: 'Noch keine Favoriten',
              text: 'Tippe in einem Automatenprofil auf das Herz, um ihn hier zu speichern.',
              mood: Mood.sleep,
            ),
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
