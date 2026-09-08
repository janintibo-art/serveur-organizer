import 'package:flutter/material.dart';

import '../main.dart';
import '../services/app_controller.dart';
import '../services/audio_player_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final s = app.settings;

        return Scaffold(
          appBar: darkAppBar(title: const Text('Réglages')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              if (audioInitError != null || startupErrors.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Palette.shu.withAlpha(20),
                    border: Border.all(color: Palette.shu),
                    borderRadius: BorderRadius.circular(radiusMd),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              size: 17, color: Palette.shu),
                          const SizedBox(width: 8),
                          Text('Démarrage',
                              style: TextStyle(
                                  color: Palette.shu,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (audioInitError != null)
                        SelectableText(
                          'La session média n\'a pas pu être ouverte. La '
                          'lecture fonctionne, mais sans commandes sur '
                          'l\'écran verrouillé.\n\n$audioInitError',
                          style: TextStyle(
                              color: Palette.muted,
                              fontSize: 11.5,
                              height: 1.45),
                        ),
                      for (final e in startupErrors)
                        SelectableText(e,
                            style: TextStyle(
                                color: Palette.muted,
                                fontSize: 11.5,
                                height: 1.45)),
                    ],
                  ),
                ),
              _carte(
                icone: Icons.power_settings_new,
                titre: 'Réveil du PC',
                enfants: [
                  Text(
                    'Quand le serveur ne répond pas, l\'adresse de réveil du '
                    'serveur actif est appelée, puis l\'application attend '
                    'que la machine démarre.',
                    style: TextStyle(
                        color: Palette.muted, fontSize: 12, height: 1.4),
                  ),
                  _interrupteur(
                    valeur: s.autoWake,
                    onChanged: (v) =>
                        app.updateSettings((s) => s.autoWake = v),
                    titre: 'Réveil automatique',
                    sous: 'Sinon, le bouton reste disponible dans l\'onglet '
                        'Serveurs.',
                  ),
                ],
              ),
              _carte(
                icone: Icons.play_circle_outline,
                titre: 'Lecture',
                enfants: [
                  _interrupteur(
                    valeur: s.resumePlayback,
                    onChanged: (v) =>
                        app.updateSettings((s) => s.resumePlayback = v),
                    titre: 'Reprendre où je m\'étais arrêté',
                    sous: 'La position est enregistrée toutes les vingt '
                        'secondes, y compris en cas de coupure réseau.',
                  ),
                  const SizedBox(height: 8),
                  Text('Marquer comme terminé au-delà de '
                      '${s.finishedThreshold} %',
                      style: TextStyle(color: Palette.text, fontSize: 13.5)),
                  Slider(
                    value: s.finishedThreshold.toDouble(),
                    min: 80,
                    max: 99,
                    divisions: 19,
                    activeColor: Palette.shu,
                    inactiveColor: Palette.raised,
                    label: '${s.finishedThreshold} %',
                    onChanged: (v) => app
                        .updateSettings((s) => s.finishedThreshold = v.round()),
                  ),
                  Text(
                    'Au-delà de ce seuil, le fichier disparaît de la liste '
                    'des reprises.',
                    style: TextStyle(
                        color: Palette.muted, fontSize: 11.5, height: 1.4),
                  ),
                ],
              ),
              _carte(
                icone: Icons.palette_outlined,
                titre: 'Apparence',
                enfants: [
                  for (final theme in appThemes) _tuileTheme(theme, s.themeId),
                ],
              ),
              _carte(
                icone: Icons.info_outline,
                titre: 'À propos',
                enfants: [
                  Text(
                    'Cette application ne lit que des fichiers distants. Le '
                    'serveur tourne sur ton PC : c\'est le script Python '
                    'fourni à part.\n\n'
                    'Rien n\'est copié sur le téléphone. Seules les positions '
                    'de lecture et les réglages sont enregistrés localement.',
                    style: TextStyle(
                        color: Palette.muted, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _carte({
    required IconData icone,
    required String titre,
    required List<Widget> enfants,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: Palette.surface,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 3, height: 15, color: Palette.shu),
              const SizedBox(width: 8),
              Icon(icone, size: 17, color: Palette.kin),
              const SizedBox(width: 8),
              Text(titre,
                  style: TextStyle(
                      color: Palette.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          ...enfants,
        ],
      ),
    );
  }

  Widget _interrupteur({
    required bool valeur,
    required ValueChanged<bool> onChanged,
    required String titre,
    required String sous,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: valeur,
      onChanged: onChanged,
      title: Text(titre, style: TextStyle(color: Palette.text, fontSize: 14)),
      subtitle: Text(sous,
          style: TextStyle(color: Palette.muted, fontSize: 12, height: 1.35)),
    );
  }

  Widget _tuileTheme(AppTheme theme, String choisi) {
    final actif = theme.id == choisi;
    return GestureDetector(
      onTap: () async {
        await app.updateSettings((s) => s.themeId = theme.id);
        Palette.apply(theme.id);
        app.refresh();
        if (mounted) setState(() {});
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.surface,
          border: Border.all(
              color: actif ? theme.shu : theme.line, width: actif ? 2 : 1),
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        child: Row(
          children: [
            for (final c in [theme.shu, theme.kin, theme.sakura])
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.line),
                ),
              ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(theme.name,
                      style: TextStyle(
                          color: theme.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700)),
                  Text(theme.description,
                      style: TextStyle(
                          color: theme.muted, fontSize: 11, height: 1.3)),
                ],
              ),
            ),
            if (actif) Icon(Icons.check_circle, color: theme.shu, size: 20),
          ],
        ),
      ),
    );
  }
}
