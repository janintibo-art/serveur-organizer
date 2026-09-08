import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../main.dart';
import '../services/audio_player_service.dart';

/// Écran de lecture audio.
class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  static String duree(Duration d) {
    final m = d.inMinutes.remainder(60).toString();
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:${m.padLeft(2, '0')}:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: audio.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data;

        return Scaffold(
          appBar: darkAppBar(
            title: const Text('Lecture'),
            actions: [
              IconButton(
                tooltip: 'File d\'attente',
                onPressed: () => _file(context),
                icon: const Icon(Icons.queue_music),
              ),
            ],
          ),
          body: item == null
              ? Center(
                  child: Text('Rien en cours.',
                      style: TextStyle(color: Palette.muted)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  children: [
                    Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          color: Palette.raised,
                          border: Border.all(color: Palette.line),
                          borderRadius: BorderRadius.circular(radiusMd),
                        ),
                        child: Icon(Icons.audiotrack,
                            size: 72, color: Palette.muted),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(item.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Palette.text,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            height: 1.25)),
                    if (item.album != null) ...[
                      const SizedBox(height: 6),
                      Text(item.album!,
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(color: Palette.kin, fontSize: 13)),
                    ],
                    const SizedBox(height: 4),
                    Text(item.artist ?? '',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(color: Palette.muted, fontSize: 12)),
                    const SizedBox(height: 26),
                    _progression(),
                    const SizedBox(height: 10),
                    _commandes(),
                  ],
                ),
        );
      },
    );
  }

  Widget _progression() {
    return StreamBuilder<Duration>(
      stream: audio.player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final total = audio.player.duration ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        final valeur =
            position.inMilliseconds.clamp(0, total.inMilliseconds).toDouble();

        return Column(
          children: [
            SliderTheme(
              data: SliderThemeData(
                activeTrackColor: Palette.shu,
                inactiveTrackColor: Palette.raised,
                thumbColor: Palette.shu,
                trackHeight: 3,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 6),
              ),
              child: Slider(
                value: max == 0 ? 0 : valeur,
                max: max == 0 ? 1 : max,
                onChanged: (v) =>
                    audio.seek(Duration(milliseconds: v.round())),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(duree(position),
                      style:
                          TextStyle(color: Palette.muted, fontSize: 11.5)),
                  Text(duree(total),
                      style:
                          TextStyle(color: Palette.muted, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _commandes() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        StreamBuilder<bool>(
          stream: audio.player.shuffleModeEnabledStream,
          builder: (context, snap) {
            final actif = snap.data ?? false;
            return IconButton(
              iconSize: 22,
              color: actif ? Palette.shu : Palette.muted,
              onPressed: () => audio.setShuffle(!actif),
              icon: const Icon(Icons.shuffle),
            );
          },
        ),
        IconButton(
          iconSize: 34,
          color: Palette.text,
          onPressed: audio.skipToPrevious,
          icon: const Icon(Icons.skip_previous),
        ),
        StreamBuilder<bool>(
          stream: audio.player.playingStream,
          builder: (context, snap) {
            final joue = snap.data ?? false;
            return IconButton(
              iconSize: 62,
              color: Palette.shu,
              onPressed: joue ? audio.pause : audio.play,
              icon: Icon(joue
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_filled),
            );
          },
        ),
        IconButton(
          iconSize: 34,
          color: Palette.text,
          onPressed: audio.skipToNext,
          icon: const Icon(Icons.skip_next),
        ),
        StreamBuilder<LoopMode>(
          stream: audio.player.loopModeStream,
          builder: (context, snap) {
            final mode = snap.data ?? LoopMode.off;
            return IconButton(
              iconSize: 22,
              color: mode == LoopMode.off ? Palette.muted : Palette.shu,
              onPressed: () => audio.setRepeat(switch (mode) {
                LoopMode.off => LoopMode.all,
                LoopMode.all => LoopMode.one,
                LoopMode.one => LoopMode.off,
              }),
              icon: Icon(
                  mode == LoopMode.one ? Icons.repeat_one : Icons.repeat),
            );
          },
        ),
      ],
    );
  }

  void _file(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.surface,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: ListView.builder(
            itemCount: audio.entries.length,
            itemBuilder: (context, i) {
              final e = audio.entries[i];
              final courant = audio.player.currentIndex == i;
              return ListTile(
                dense: true,
                leading: Icon(Icons.music_note,
                    size: 20,
                    color: courant ? Palette.shu : Palette.muted),
                title: Text(e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        color: courant ? Palette.shu : Palette.text)),
                onTap: () {
                  audio.skipToQueueItem(i);
                  Navigator.pop(ctx);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
