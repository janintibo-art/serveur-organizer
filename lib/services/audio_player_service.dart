import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

import '../models/server_profile.dart';
import 'app_controller.dart';
import 'server_api.dart';

/// Lecture audio en flux depuis le serveur, écran éteint compris.
class AudioHandlerDistant extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final AudioPlayer player = AudioPlayer();

  List<RemoteEntry> entries = [];
  ServerProfile? server;

  Timer? _autoSave;

  AudioHandlerDistant() {
    _relayer();
    // La position est enregistrée régulièrement : reprendre une longue
    // écoute a autant de sens qu'un film.
    _autoSave = Timer.periodic(const Duration(seconds: 20), (_) => noter());
  }

  void _relayer() {
    player.playbackEventStream.listen((event) {
      playbackState.add(playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
      ));
    });

    player.currentIndexStream.listen((index) {
      if (index == null || index >= entries.length) return;
      mediaItem.add(_versMediaItem(entries[index]));
    });
  }

  MediaItem _versMediaItem(RemoteEntry e) {
    // Le serveur ne lit pas les étiquettes : le nom de fichier est tout
    // ce dont on dispose pour l'écran verrouillé.
    final nom = e.name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    return MediaItem(
      id: e.path,
      title: nom,
      artist: server?.name ?? 'Serveur',
      album: e.path.contains('/')
          ? e.path.split('/')[e.path.split('/').length - 2]
          : null,
    );
  }

  /// Remplace la file par des fichiers distants.
  Future<void> jouerDistant(
    ServerProfile s,
    List<RemoteEntry> liste, {
    int index = 0,
  }) async {
    if (liste.isEmpty) return;
    server = s;
    entries = liste;
    queue.add(liste.map(_versMediaItem).toList());

    await player.setAudioSource(
      ConcatenatingAudioSource(
        children: liste
            .map((e) => AudioSource.uri(
                  Uri.parse(ServerApi.fileUrl(s, e.path)),
                  tag: _versMediaItem(e),
                ))
            .toList(),
      ),
      initialIndex: index.clamp(0, liste.length - 1),
    );

    // Reprise éventuelle du morceau choisi.
    final reprise = app.resumeFor(s, liste[index].path);
    if (app.settings.resumePlayback &&
        reprise != null &&
        !reprise.finished &&
        reprise.positionMs > 15000) {
      await player.seek(Duration(milliseconds: reprise.positionMs),
          index: index);
    }

    await player.play();
  }

  void noter() {
    final s = server;
    final index = player.currentIndex;
    if (s == null || index == null || index >= entries.length) return;
    final duree = player.duration;
    if (duree == null || duree.inMilliseconds <= 0) return;

    app.noteProgress(
      server: s,
      path: entries[index].path,
      name: entries[index].name,
      positionMs: player.position.inMilliseconds,
      durationMs: duree.inMilliseconds,
      video: false,
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() async {
    noter();
    await player.pause();
  }

  @override
  Future<void> stop() async {
    noter();
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() async {
    noter();
    await player.seekToNext();
  }

  @override
  Future<void> skipToPrevious() async {
    if (player.position.inSeconds > 3) {
      await player.seek(Duration.zero);
    } else {
      noter();
      await player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= entries.length) return;
    noter();
    await player.seek(Duration.zero, index: index);
  }

  Future<void> setShuffle(bool actif) async {
    await player.setShuffleModeEnabled(actif);
    if (actif) await player.shuffle();
  }

  Future<void> setRepeat(LoopMode mode) => player.setLoopMode(mode);

  Future<void> setSpeed(double vitesse) => player.setSpeed(vitesse);

  void arreterMinuterie() => _autoSave?.cancel();
}

late AudioHandlerDistant audio;

/// Message d'erreur si la session média n'a pas pu être ouverte.
String? audioInitError;

Future<void> initAudio() async {
  try {
    audio = await AudioService.init(
      builder: () => AudioHandlerDistant(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.serveurorganizer.audio',
        androidNotificationChannelName: 'Lecture',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (e) {
    // Sans session média, la lecture fonctionne encore, mais sans
    // commandes sur l'écran verrouillé. Mieux vaut ça qu'un écran vide.
    audioInitError = e.toString();
    audio = AudioHandlerDistant();
  }
}
