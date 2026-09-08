import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../main.dart';
import '../models/server_profile.dart';

class AppSettings {
  String themeId = 'encre';

  /// Réveille automatiquement le PC quand le serveur ne répond pas.
  bool autoWake = true;

  /// Reprend la lecture là où elle s'était arrêtée.
  bool resumePlayback = true;

  /// Marque un fichier comme vu au-delà de ce pourcentage.
  int finishedThreshold = 94;

  Map<String, dynamic> toJson() => {
        'themeId': themeId,
        'autoWake': autoWake,
        'resumePlayback': resumePlayback,
        'finishedThreshold': finishedThreshold,
      };

  static AppSettings fromJson(Map<String, dynamic> j) {
    final s = AppSettings();
    s.themeId = j['themeId'] as String? ?? 'encre';
    s.autoWake = j['autoWake'] as bool? ?? true;
    s.resumePlayback = j['resumePlayback'] as bool? ?? true;
    s.finishedThreshold = j['finishedThreshold'] as int? ?? 94;
    return s;
  }
}

final AppController app = AppController();

class AppController extends ChangeNotifier {
  List<ServerProfile> servers = [];
  String? activeServerId;

  /// Positions mémorisées, indexées par serveur et chemin.
  Map<String, Resume> resumes = {};

  /// Chemins mis de côté.
  List<String> favorites = [];

  AppSettings settings = AppSettings();

  String? saveError;
  File? _file;

  ServerProfile? get active {
    if (servers.isEmpty) return null;
    for (final s in servers) {
      if (s.id == activeServerId) return s;
    }
    return servers.first;
  }

  static String keyFor(ServerProfile s, String path) => '${s.id}|$path';

  Future<File> _storeFile() async {
    if (_file != null) return _file!;
    final dir = await getApplicationSupportDirectory();
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _file = File(p.join(dir.path, 'serveurs.json'));
    return _file!;
  }

  Future<void> load() async {
    final f = await _storeFile();
    for (final candidat in [f, File('${f.path}.bak')]) {
      if (!candidat.existsSync()) continue;
      if (await _loadFrom(candidat)) break;
    }
    Palette.apply(settings.themeId);
    notifyListeners();
  }

  Future<bool> _loadFrom(File file) async {
    try {
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      servers = (data['servers'] as List? ?? [])
          .map((e) =>
              ServerProfile.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      activeServerId = data['activeServerId'] as String?;
      settings = AppSettings.fromJson(
          Map<String, dynamic>.from(data['settings'] as Map? ?? {}));
      favorites =
          (data['favorites'] as List? ?? []).map((e) => e.toString()).toList();
      resumes = {
        for (final e in data['resumes'] as List? ?? [])
          (e as Map)['key'].toString():
              Resume.fromJson(Map<String, dynamic>.from(e)),
      };
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> save() async {
    try {
      final f = await _storeFile();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(snapshot()), flush: true);
      if (f.existsSync()) {
        try {
          await f.copy('${f.path}.bak');
        } catch (_) {}
      }
      await tmp.rename(f.path);
      saveError = null;
    } catch (_) {
      saveError = 'Les réglages n\'ont pas pu être enregistrés.';
      notifyListeners();
    }
  }

  Map<String, dynamic> snapshot() => {
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'servers': servers.map((s) => s.toJson()).toList(),
        'activeServerId': activeServerId,
        'settings': settings.toJson(),
        'favorites': favorites,
        'resumes': resumes.values.map((r) => r.toJson()).toList(),
      };

  void refresh() => notifyListeners();

  Future<void> updateSettings(void Function(AppSettings s) change) async {
    change(settings);
    await save();
    notifyListeners();
  }

  // ---------------------------------------------------------------- serveurs

  Future<ServerProfile> addServer({
    required String name,
    required String url,
    String token = '',
    String wakeUrl = '',
    int wakeWaitSeconds = 60,
  }) async {
    final serveur = ServerProfile(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim().isEmpty ? 'Serveur' : name.trim(),
      url: url,
      token: token,
      wakeUrl: wakeUrl,
      wakeWaitSeconds: wakeWaitSeconds,
    );
    servers.add(serveur);
    activeServerId ??= serveur.id;
    await save();
    notifyListeners();
    return serveur;
  }

  Future<void> updateServer(ServerProfile serveur) async {
    await save();
    notifyListeners();
  }

  Future<void> removeServer(ServerProfile serveur) async {
    servers.remove(serveur);
    resumes.removeWhere((_, r) => r.serverId == serveur.id);
    if (activeServerId == serveur.id) {
      activeServerId = servers.isEmpty ? null : servers.first.id;
    }
    await save();
    notifyListeners();
  }

  Future<void> setActive(ServerProfile serveur) async {
    activeServerId = serveur.id;
    await save();
    notifyListeners();
  }

  // ------------------------------------------------------------- reprises

  Resume? resumeFor(ServerProfile s, String path) =>
      resumes[keyFor(s, path)];

  Future<void> noteProgress({
    required ServerProfile server,
    required String path,
    required String name,
    required int positionMs,
    required int durationMs,
    required bool video,
  }) async {
    if (durationMs <= 0) return;
    final cle = keyFor(server, path);

    // Une position dans les premières secondes ne mérite pas d'être
    // retenue : c'est du bruit dans la liste des reprises.
    if (positionMs < 15000) {
      resumes.remove(cle);
    } else {
      resumes[cle] = Resume(
        key: cle,
        name: name,
        path: path,
        serverId: server.id,
        positionMs: positionMs,
        durationMs: durationMs,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        video: video,
      );
    }
    await save();
    notifyListeners();
  }

  /// Reprises les plus récentes, terminées exclues.
  List<Resume> get recent {
    final list = resumes.values.where((r) => !r.finished).toList();
    list.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return list;
  }

  Future<void> forgetResume(Resume r) async {
    resumes.remove(r.key);
    await save();
    notifyListeners();
  }

  Future<void> clearResumes() async {
    resumes.clear();
    await save();
    notifyListeners();
  }

  // -------------------------------------------------------------- favoris

  bool isFavorite(ServerProfile s, String path) =>
      favorites.contains(keyFor(s, path));

  Future<void> toggleFavorite(ServerProfile s, String path) async {
    final cle = keyFor(s, path);
    if (favorites.contains(cle)) {
      favorites.remove(cle);
    } else {
      favorites.add(cle);
    }
    await save();
    notifyListeners();
  }
}
