import 'package:flutter/material.dart';

import '../main.dart';
import '../models/server_profile.dart';
import '../services/app_controller.dart';
import '../services/audio_player_service.dart';
import '../services/server_api.dart';
import '../services/wake.dart';
import 'now_playing_screen.dart';
import 'video_player_screen.dart';

/// Parcours des dossiers publiés par le serveur actif.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key});

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  /// Fil d'Ariane : la racine virtuelle est la chaîne vide.
  final List<String> _chemin = [''];

  List<RemoteEntry> _entrees = [];
  bool _occupe = false;
  String? _message;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _charger());
  }

  String get _courant => _chemin.last;

  Future<void> _charger({bool reveilAutorise = true}) async {
    final serveur = app.active;
    if (serveur == null) {
      setState(() {
        _entrees = [];
        _message = 'Aucun serveur enregistré.';
      });
      return;
    }

    setState(() {
      _occupe = true;
      _message = null;
    });

    final entrees = _courant.isEmpty
        ? await ServerApi.roots(serveur)
        : await ServerApi.list(serveur, _courant);

    if (!mounted) return;

    if (entrees.isEmpty && ServerApi.lastError != null) {
      // Injoignable : on tente le réveil, une seule fois.
      final peutReveiller = reveilAutorise &&
          app.settings.autoWake &&
          serveur.hasWake &&
          (ServerApi.lastError ?? '').contains('injoignable');

      if (peutReveiller) {
        final ok = await Wake.wakeAndWait(
          serveur,
          onProgress: (m) {
            if (mounted) setState(() => _message = m);
          },
        );
        if (!mounted) return;
        if (ok) return _charger(reveilAutorise: false);
        setState(() {
          _occupe = false;
          _message = Wake.lastError ?? 'Serveur injoignable.';
        });
        return;
      }

      setState(() {
        _occupe = false;
        _entrees = [];
        _message = ServerApi.lastError;
      });
      return;
    }

    setState(() {
      _occupe = false;
      _entrees = entrees;
      _message = entrees.isEmpty ? 'Dossier vide.' : null;
    });
  }

  void _ouvrir(RemoteEntry entree) {
    setState(() => _chemin.add(entree.path));
    _charger();
  }

  void _remonter() {
    if (_chemin.length <= 1) return;
    setState(() => _chemin.removeLast());
    _charger();
  }

  Future<void> _lire(RemoteEntry entree) async {
    final serveur = app.active;
    if (serveur == null) return;

    if (entree.kind == RemoteKind.video) {
      final videos =
          _entrees.where((e) => e.kind == RemoteKind.video).toList();
      final index = videos.indexWhere((e) => e.path == entree.path);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPlayerScreen(
            server: serveur,
            entries: videos,
            startIndex: index < 0 ? 0 : index,
          ),
        ),
      );
      return;
    }

    // Audio : toute la file du dossier part dans le lecteur de fond.
    final pistes = _entrees.where((e) => e.kind == RemoteKind.audio).toList();
    final index = pistes.indexWhere((e) => e.path == entree.path);
    await audio.jouerDistant(serveur, pistes,
        index: index < 0 ? 0 : index);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NowPlayingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final serveur = app.active;
        final q = _query.trim().toLowerCase();
        final visibles = _entrees
            .where((e) =>
                e.kind != RemoteKind.image &&
                e.kind != RemoteKind.other &&
                (q.isEmpty || e.name.toLowerCase().contains(q)))
            .toList();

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
                    Expanded(
                      child: Text(
                        _courant.isEmpty
                            ? 'Parcourir'
                            : _courant.split('/').last,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 11, top: 1),
                  child: Text(
                    serveur?.name ?? 'Aucun serveur',
                    style: TextStyle(
                        color: Palette.muted,
                        fontSize: 10.5,
                        letterSpacing: 0.8),
                  ),
                ),
              ],
            ),
            actions: [
              if (_chemin.length > 1)
                IconButton(
                  tooltip: 'Dossier parent',
                  onPressed: _remonter,
                  icon: const Icon(Icons.arrow_upward),
                ),
              IconButton(
                tooltip: 'Recharger',
                onPressed: _occupe ? null : () => _charger(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: Column(
            children: [
              if (_occupe)
                LinearProgressIndicator(
                    minHeight: 3,
                    backgroundColor: Palette.raised,
                    color: Palette.shu),
              if (_entrees.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: fieldDecoration(
                      hintText: 'Filtrer ce dossier',
                      prefixIcon:
                          Icon(Icons.search, color: Palette.muted, size: 20),
                    ),
                  ),
                ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Palette.muted, fontSize: 13, height: 1.5),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.fromLTRB(
                      _courant.isEmpty ? 16 : 0, 8, _courant.isEmpty ? 16 : 0, 90),
                  itemCount: visibles.length,
                  itemBuilder: (context, i) => _ligne(visibles[i], serveur),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Icône déduite du nom du dossier publié : c'est le serveur qui décide
  /// des catégories, l'application ne fait que les reconnaître.
  static IconData _iconeCategorie(String nom) {
    final n = nom.toLowerCase();
    if (n.contains('film') || n.contains('movie')) return Icons.movie;
    if (n.contains('serie') || n.contains('série') || n.contains('show')) {
      return Icons.live_tv;
    }
    if (n.contains('anime') || n.contains('manga')) return Icons.animation;
    if (n.contains('music') || n.contains('musique') || n.contains('audio')) {
      return Icons.library_music;
    }
    if (n.contains('jeunesse') || n.contains('enfant') || n.contains('kids')) {
      return Icons.child_care;
    }
    if (n.contains('doc')) return Icons.public;
    return Icons.folder_special;
  }

  Widget _categorie(RemoteEntry e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Palette.surface,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(radiusMd),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Palette.raised,
            borderRadius: BorderRadius.circular(radiusSm),
          ),
          child: Icon(_iconeCategorie(e.name), color: Palette.shu),
        ),
        title: Text(e.name,
            style: TextStyle(
                color: Palette.text,
                fontSize: 15,
                fontWeight: FontWeight.w600)),
        subtitle: Text('Dossier publié par le serveur',
            style: TextStyle(color: Palette.muted, fontSize: 11.5)),
        trailing: Icon(Icons.chevron_right, color: Palette.muted),
        onTap: () => _ouvrir(e),
      ),
    );
  }

  Widget _ligne(RemoteEntry e, ServerProfile? serveur) {
    // À la racine, chaque dossier publié est une catégorie à part entière.
    if (_courant.isEmpty && e.isFolder) return _categorie(e);

    if (e.isFolder) {
      return ListTile(
        leading: Icon(Icons.folder_outlined, color: Palette.kin),
        title: Text(e.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Palette.text, fontSize: 14)),
        trailing: Icon(Icons.chevron_right, color: Palette.muted, size: 20),
        onTap: () => _ouvrir(e),
      );
    }

    if (e.kind == RemoteKind.subtitle) {
      return ListTile(
        dense: true,
        leading: Icon(Icons.subtitles_outlined,
            color: Palette.muted, size: 20),
        title: Text(e.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Palette.muted, fontSize: 12.5)),
      );
    }

    final reprise =
        serveur == null ? null : app.resumeFor(serveur, e.path);

    return ListTile(
      dense: true,
      leading: Icon(
        e.kind == RemoteKind.video
            ? Icons.movie_outlined
            : Icons.music_note,
        color: Palette.shu,
      ),
      title: Text(e.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Palette.text, fontSize: 13.5, height: 1.25)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(e.sizeLabel,
              style: TextStyle(color: Palette.muted, fontSize: 11)),
          if (reprise != null && !reprise.finished) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: reprise.ratio,
                minHeight: 3,
                backgroundColor: Palette.raised,
                color: Palette.kin,
              ),
            ),
          ],
        ],
      ),
      onTap: () => _lire(e),
    );
  }
}
