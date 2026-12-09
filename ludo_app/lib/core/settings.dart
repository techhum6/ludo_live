import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

const kAvatars = ['🦁', '🐯', '🐼', '🦊', '🐸', '🐵', '🐨', '🐶', '🐱', '🦄', '🐻', '🐰'];
const kBotNames = ['Aarav', 'Diya', 'Kabir', 'Meera', 'Rohan', 'Isha', 'Arjun', 'Sana', 'Vihaan', 'Anaya'];

/// App-wide settings + sound. Call [AppSettings.init] once at start-up.
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings I = AppSettings._();

  late SharedPreferences _p;
  String name = '';
  String avatar = kAvatars.first;
  bool sound = true, music = true, vibration = true;
  String serverUrl = kDefaultServerUrl;
  String playerId = '';
  int wins = 0, played = 0;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    name = _p.getString('name') ?? '';
    avatar = _p.getString('avatar') ?? kAvatars[math.Random().nextInt(kAvatars.length)];
    sound = _p.getBool('sound') ?? true;
    music = _p.getBool('music') ?? true;
    vibration = _p.getBool('vibration') ?? true;
    serverUrl = _p.getString('server') ?? kDefaultServerUrl;
    // One-time move from the old test server on the local network to the online one.
    if (!(_p.getBool('serverMigrated') ?? false)) {
      if (RegExp(r'^http://(10\.|192\.168\.|172\.|127\.|localhost)').hasMatch(serverUrl)) {
        serverUrl = kDefaultServerUrl;
        _p.setString('server', serverUrl);
      }
      _p.setBool('serverMigrated', true);
    }
    wins = _p.getInt('wins') ?? 0;
    played = _p.getInt('played') ?? 0;
    playerId = _p.getString('playerId') ?? '';
    if (playerId.isEmpty) {
      final r = math.Random.secure();
      playerId = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      _p.setString('playerId', playerId);
    }
    await Sfx.init();
  }

  String get displayName => name.trim().isEmpty ? 'You' : name.trim();

  void update({String? name, String? avatar, bool? sound, bool? music, bool? vibration, String? serverUrl}) {
    if (name != null) _p.setString('name', this.name = name);
    if (avatar != null) _p.setString('avatar', this.avatar = avatar);
    if (sound != null) _p.setBool('sound', this.sound = sound);
    if (vibration != null) _p.setBool('vibration', this.vibration = vibration);
    if (serverUrl != null) _p.setString('server', this.serverUrl = serverUrl);
    if (music != null) {
      _p.setBool('music', this.music = music);
      music ? Sfx.startMusic() : Sfx.stopMusic();
    }
    notifyListeners();
  }

  /// Pings the online server so a sleeping free host starts waking up early.
  Future<void> wakeServer() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 60);
    try {
      final req = await client.getUrl(Uri.parse(serverUrl));
      final res = await req.close().timeout(const Duration(seconds: 70));
      await res.drain<void>();
    } catch (_) {
      // Offline or wrong address — the Play Online screen will show the error.
    } finally {
      client.close(force: true);
    }
  }

  void recordGame({required bool won}) {
    _p.setInt('played', ++played);
    if (won) _p.setInt('wins', ++wins);
    notifyListeners();
  }
}

enum Snd { click, dice, step, capture, home, win, turn, six, ladder, snake, firework }

/// Sound effects + background music.
class Sfx {
  static final Map<Snd, AudioPool> _pools = {};
  static final Map<Snd, Duration> _lengths = {};
  static AudioPlayer? _music;
  static bool _musicWanted = false;
  static bool _musicSuppressed = false;

  static Future<void> init() async {
    try {
      // Mix with other audio so sounds never steal focus from video-call audio.
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      for (final s in Snd.values) {
        _lengths[s] = await _wavLength('assets/sounds/${s.name}.wav');
        _pools[s] = await AudioPool.create(
          source: AssetSource('sounds/${s.name}.wav'),
          maxPlayers: s == Snd.step || s == Snd.firework ? 4 : 2,
          playerMode: PlayerMode.lowLatency,
        );
      }
    } catch (e) {
      debugPrint('sound init failed: $e');
    }
  }

  /// Length of a 16-bit PCM WAV asset, read from its header.
  static Future<Duration> _wavLength(String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final byteRate = data.getUint32(28, Endian.little);
      return Duration(microseconds: ((data.lengthInBytes - 44) / byteRate * 1e6).round());
    } catch (_) {
      return const Duration(seconds: 3);
    }
  }

  static Future<void> play(Snd s, {double volume = 1}) async {
    if (!AppSettings.I.sound) return;
    final pool = _pools[s];
    if (pool == null) return;
    try {
      // In low-latency mode the pool never gets its player back by itself, so
      // every sound used to leave a player behind until Android ran out and the
      // audio started crackling. Hand the player back once the sound has ended.
      final stop = await pool.start(volume: volume);
      Timer(_lengths[s]! + const Duration(milliseconds: 120), () => stop().catchError((Object _) {}));
    } catch (_) {}
  }

  static void haptic([bool heavy = false]) {
    if (!AppSettings.I.vibration) return;
    heavy ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
  }

  static Future<void> startMusic() async {
    _musicWanted = true;
    if (!AppSettings.I.music || _musicSuppressed) return;
    try {
      final m = _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      if (m.state == PlayerState.playing) return;
      await m.setVolume(0.35);
      await m.play(AssetSource('sounds/music.wav'));
    } catch (e) {
      debugPrint('music failed: $e');
    }
  }

  static Future<void> stopMusic() async {
    _musicWanted = false;
    await _music?.pause();
  }

  /// Pause music while something else needs the audio (e.g. a video call).
  static Future<void> suppressMusic(bool on) async {
    _musicSuppressed = on;
    if (on) {
      await _music?.pause();
    } else if (_musicWanted) {
      await startMusic();
    }
  }

  static Future<void> appPaused(bool paused) async {
    if (paused) {
      await _music?.pause();
    } else if (_musicWanted && !_musicSuppressed && AppSettings.I.music) {
      await _music?.resume();
    }
  }
}
