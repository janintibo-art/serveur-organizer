import 'package:flutter/material.dart';

import '../main.dart';
import '../models/server_profile.dart';
import '../services/app_controller.dart';
import '../services/audio_player_service.dart';
import 'now_playing_screen.dart';
import 'video_player_screen.dart';

/// Reprises : ce qui a été commencé et pas terminé, tous serveurs confondus.
class RecentScreen extends StatelessWidget {
  const RecentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final reprises = app.recent;

        return Scaffold(
          appBar: darkAppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(width: 3, height: 18, color: Palette.shu),
                    const SizedBox(width: 8),
                    const Text('Reprendre'),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 11, top: 1),
                  child: Text(
                      reprises.isEmpty
                          ? 'Rien en cours'
                          : '${reprises.length} en cours',
                      style: TextStyle(
                          color: Palette.muted,
                          fontSize: 10.5,
                          letterSpacing: 0.8)),
                ),
              ],
            ),
            actions: [
              if (reprises.isNotEmpty)
                IconButton(
                  tooltip: 'Tout oublier',
                  onPressed: () => _confirmerVidage(context),
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
            ],
          ),
          body: reprises.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Les fichiers commencés apparaîtront ici, avec leur '
                      'position, pour être repris d\'un geste.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Palette.muted, height: 1.5, fontSize: 13.5),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: reprises.length,
                  itemBuilder: (context, i) =>
                      _ligne(context, reprises[i]),
                ),
        );
      },
    );
  }

  Widget _ligne(BuildContext context, Resume r) {
    final serveur = app.servers.where((s) => s.id == r.serverId).toList();
    final nomServeur =
        serveur.isEmpty ? 'Serveur inconnu' : serveur.first.name;

    return Dismissible(
      key: ValueKey(r.key),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Palette.shu,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => app.forgetResume(r),
      child: ListTile(
        leading: Icon(
          r.video ? Icons.movie_outlined : Icons.music_note,
          color: Palette.shu,
        ),
        title: Text(r.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style:
                TextStyle(color: Palette.text, fontSize: 13.5, height: 1.25)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: r.ratio,
                minHeight: 3,
                backgroundColor: Palette.raised,
                color: Palette.kin,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$nomServeur · ${(r.ratio * 100).round()} % · '
              '${NowPlayingScreen.duree(Duration(milliseconds: r.positionMs))}',
              style: TextStyle(color: Palette.muted, fontSize: 11),
            ),
          ],
        ),
        onTap: serveur.isEmpty ? null : () => _reprendre(context, r, serveur.first),
      ),
    );
  }

  Future<void> _reprendre(
      BuildContext context, Resume r, ServerProfile s) async {
    final entree = RemoteEntry(
      name: r.name,
      path: r.path,
      kind: r.video ? RemoteKind.video : RemoteKind.audio,
    );

    if (r.video) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              VideoPlayerScreen(server: s, entries: [entree]),
        ),
      );
      return;
    }

    await audio.jouerDistant(s, [entree]);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NowPlayingScreen()),
    );
  }

  Future<void> _confirmerVidage(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Palette.surface,
        title: const Text('Tout oublier ?'),
        content: const Text(
            'Les positions mémorisées seront effacées. Rien n\'est supprimé '
            'sur le serveur.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.shu),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Oublier'),
          ),
        ],
      ),
    );
    if (ok == true) await app.clearResumes();
  }
}
