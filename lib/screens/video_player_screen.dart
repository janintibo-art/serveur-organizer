import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../main.dart';
import '../models/server_profile.dart';
import '../services/app_controller.dart';
import '../services/server_api.dart';

/// Lecteur vidéo en flux depuis le serveur.
///
/// Le serveur répondant aux requêtes partielles, l'avance dans un film
/// ne retélécharge pas le fichier depuis le début.
class VideoPlayerScreen extends StatefulWidget {
  final ServerProfile server;
  final List<RemoteEntry> entries;
  final int startIndex;

  const VideoPlayerScreen({
    super.key,
    required this.server,
    required this.entries,
    this.startIndex = 0,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _autoSave;
  Timer? _noticeTimer;

  int _index = 0;
  bool _seeked = false;
  double _rate = 1.0;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _index = widget.startIndex.clamp(0, widget.entries.length - 1);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _ouvrir();

    _subs.add(_player.stream.error.listen((message) {
      if (message.trim().isEmpty) return;
      _flash('Erreur de lecture : $message');
    }));

    _subs.add(_player.stream.duration.listen((_) => _reprendre()));

    _subs.add(_player.stream.completed.listen((fini) {
      if (fini) _suivant();
    }));

    // Enregistrement régulier : une coupure réseau ne doit pas faire
    // perdre la position.
    _autoSave = Timer.periodic(const Duration(seconds: 20), (_) => _noter());
  }

  @override
  void dispose() {
    _noter();
    for (final s in _subs) {
      s.cancel();
    }
    _autoSave?.cancel();
    _noticeTimer?.cancel();
    _player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  RemoteEntry get _courant => widget.entries[_index];

  Future<void> _ouvrir() async {
    _seeked = false;
    final url = ServerApi.fileUrl(widget.server, _courant.path);
    await _player.open(Media(url));
    await _player.setRate(_rate);
  }

  /// Reprend la position mémorisée, une seule fois par fichier.
  void _reprendre() {
    if (_seeked || !app.settings.resumePlayback) return;
    final duree = _player.state.duration;
    if (duree.inSeconds <= 0) return;

    final reprise = app.resumeFor(widget.server, _courant.path);
    if (reprise != null && !reprise.finished && reprise.positionMs > 15000) {
      _player.seek(Duration(milliseconds: reprise.positionMs));
      _flash('Reprise à ${_duree(Duration(milliseconds: reprise.positionMs))}');
    }
    _seeked = true;
  }

  void _noter() {
    final duree = _player.state.duration;
    if (duree.inMilliseconds <= 0) return;
    app.noteProgress(
      server: widget.server,
      path: _courant.path,
      name: _courant.name,
      positionMs: _player.state.position.inMilliseconds,
      durationMs: duree.inMilliseconds,
      video: true,
    );
  }

  void _suivant() {
    _noter();
    if (_index + 1 >= widget.entries.length) return;
    setState(() => _index++);
    _ouvrir();
  }

  void _precedent() {
    _noter();
    if (_index == 0) return;
    setState(() => _index--);
    _ouvrir();
  }

  void _deplacer(int secondes) {
    final cible = _player.state.position + Duration(seconds: secondes);
    _player.seek(cible < Duration.zero ? Duration.zero : cible);
  }

  void _flash(String message) {
    setState(() => _notice = message);
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  static String _duree(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withAlpha(160),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(_courant.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14)),
        actions: [
          IconButton(
            tooltip: 'Reculer de 10 s',
            onPressed: () => _deplacer(-10),
            icon: const Icon(Icons.replay_10),
          ),
          IconButton(
            tooltip: 'Avancer de 30 s',
            onPressed: () => _deplacer(30),
            icon: const Icon(Icons.forward_30),
          ),
          PopupMenuButton<double>(
            color: Palette.surface,
            tooltip: 'Vitesse',
            onSelected: (v) {
              setState(() => _rate = v);
              _player.setRate(v);
            },
            itemBuilder: (_) => [
              for (final v in [0.75, 1.0, 1.25, 1.5, 2.0])
                PopupMenuItem(value: v, child: Text('${v}x')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text('${_rate}x',
                    style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
          if (widget.entries.length > 1) ...[
            IconButton(
              onPressed: _index == 0 ? null : _precedent,
              icon: const Icon(Icons.skip_previous),
            ),
            IconButton(
              onPressed:
                  _index + 1 >= widget.entries.length ? null : _suivant,
              icon: const Icon(Icons.skip_next),
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Video(
              controller: _controller,
              controls: AdaptiveVideoControls,
              fit: BoxFit.contain,
            ),
          ),
          if (_notice != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 90,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(200),
                  borderRadius: BorderRadius.circular(radiusSm),
                ),
                child: Text(_notice!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12.5, height: 1.4)),
              ),
            ),
        ],
      ),
    );
  }
}
