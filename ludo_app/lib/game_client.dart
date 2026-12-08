import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'core/settings.dart';
import 'ludo/ludo_controller.dart';
import 'ludo/ludo_engine.dart';
import 'rtc_mesh.dart';

/* ---------------- data from the server ---------------- */

class Player {
  Player.fromJson(Map j)
      : id = j['id'] as String,
        name = j['name'] as String,
        avatar = (j['avatar'] as String?) ?? '🙂',
        color = j['color'] as String?,
        connected = j['connected'] == true,
        socketId = j['socketId'] as String?,
        mic = j['mic'] == true,
        cam = j['cam'] == true;
  final String id, name, avatar;
  final String? color, socketId;
  final bool connected, mic, cam;
}

LudoMove _moveFromJson(Map j) => LudoMove(
      seq: j['seq'] as int,
      color: j['color'] as String,
      token: j['token'] as int,
      from: j['from'] as int,
      to: j['to'] as int,
      captured: [
        for (final c in j['captured'] as List) (color: c['color'] as String, token: c['token'] as int, pos: c['pos'] as int)
      ],
    );

class GameState {
  GameState.fromJson(Map j)
      : colors = List<String>.from(j['colors'] as List),
        tokens = {for (final e in (j['tokens'] as Map).entries) e.key as String: List<int>.from(e.value as List)},
        current = j['current'] as String,
        phase = j['phase'] as String,
        dice = j['dice'] as int?,
        rollSeq = j['rollSeq'] as int,
        moves = List<int>.from(j['moves'] as List),
        passReason = j['passReason'] as String?,
        finished = List<String>.from(j['finished'] as List),
        lastMove = j['lastMove'] == null ? null : _moveFromJson(j['lastMove'] as Map);
  final List<String> colors, finished;
  final Map<String, List<int>> tokens;
  final String current, phase;
  final int? dice;
  final int rollSeq;
  final List<int> moves;
  final String? passReason;
  final LudoMove? lastMove;
}

class RoomState {
  RoomState.fromJson(Map j)
      : code = j['code'] as String,
        hostId = j['hostId'] as String,
        status = j['status'] as String,
        players = [for (final p in j['players'] as List) Player.fromJson(p as Map)],
        game = j['game'] == null ? null : GameState.fromJson(j['game'] as Map);
  final String code, hostId, status;
  final List<Player> players;
  final GameState? game;
}

class ChatMsg {
  ChatMsg({required this.text, this.name, this.color, this.system = false});
  final String text;
  final String? name, color;
  final bool system;
}

/* ---------------- online client ---------------- */

class GameClient extends LudoController {
  GameClient({required this.serverUrl, required this.name, required this.avatar, required this.playerId});

  final String serverUrl, name, avatar, playerId;
  io.Socket? _socket;
  String? _code;
  RtcMesh? mesh;
  MediaStream? localStream;
  bool micOn = false, camOn = false;
  bool connected = false;
  bool _left = false;

  RoomState? room;
  final List<ChatMsg> chat = [];
  int unreadChat = 0;
  bool chatOpen = false;
  int _lastMoveSeq = 0, _lastRollSeq = 0;

  /* ---------- LudoController ---------- */

  GameState? get game => room?.game;
  bool get _playing => room?.status == 'playing' && game != null;

  @override
  List<String> get colors => game?.colors ?? const [];
  @override
  String? get current => _playing ? game!.current : null;
  @override
  String get phase => game?.phase ?? 'roll';
  @override
  String? get passReason => game?.passReason;
  @override
  List<String> get finished => game?.finished ?? const [];
  @override
  bool get isOver => room?.status == 'over';
  @override
  Map<String, List<int>>? get latestTokens => game?.tokens;

  @override
  List<Seat> get seats => [
        for (final p in room?.players ?? <Player>[])
          if (p.color != null)
            Seat(
              color: p.color!,
              name: p.name,
              avatar: p.avatar,
              isLocalHuman: p.id == playerId,
              online: p.connected,
              id: p.id,
            ),
      ];

  Player? get me => room?.players.where((p) => p.id == playerId).firstOrNull;
  String? get myColor => me?.color;
  bool get isHost => room?.hostId == playerId;
  bool get isMyTurn => _playing && game!.current == myColor;

  @override
  bool get canRoll => isMyTurn && game!.phase == 'roll' && !animating && !diceRolling;

  @override
  Set<String> get movable => (isMyTurn && game!.phase == 'move' && !animating && !diceRolling)
      ? {for (final i in game!.moves) '$myColor:$i'}
      : const {};

  Player? playerOfColor(String? c) => room?.players.where((p) => p.color == c).firstOrNull;

  @override
  void roll() {
    if (canRoll) _socket?.emit('roll');
  }

  @override
  void move(int idx) => _socket?.emit('move', {'token': idx});

  /* ---------- connect / join ---------- */

  /// Connects and joins (code == null creates a room). Returns an error message or null.
  Future<String?> join({String? code, required bool wantVideo, required bool wantAudio}) async {
    localStream = await _getMedia(wantVideo, wantAudio);
    micOn = localStream?.getAudioTracks().isNotEmpty ?? false;
    camOn = localStream?.getVideoTracks().isNotEmpty ?? false;
    if (localStream != null) {
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (_) {}
    }

    final done = Completer<String?>();
    final s = io.io(
      serverUrl,
      io.OptionBuilder().setTransports(['websocket']).disableAutoConnect().enableForceNew().build(),
    );
    _socket = s;

    s.onConnect((_) {
      connected = true;
      safeNotify();
      s.emitWithAck('join', {'code': _code ?? code, 'name': name, 'avatar': avatar, 'playerId': playerId},
          ack: (res) {
        final r = res as Map;
        if (r['error'] != null) {
          if (!done.isCompleted) {
            done.complete(r['error'] as String);
          } else {
            _addChat(ChatMsg(text: r['error'] as String, system: true));
          }
          return;
        }
        _code = r['code'] as String;
        mesh ??= RtcMesh(
          send: (to, data) => s.emit('signal', {'to': to, 'data': data}),
          iceServers: (r['iceServers'] as List?) ?? const [],
          localStream: localStream,
        )..onChanged = safeNotify;
        _sendMediaState();
        if (!done.isCompleted) done.complete(null);
      });
    });
    // A sleeping free server can take up to a minute to wake up, so keep retrying
    // (socket.io reconnects on its own) and only give up after the timeout below.
    s.onConnectError((_) {});
    s.onDisconnect((_) {
      connected = false;
      mesh?.closeAll();
      safeNotify();
    });
    s.on('room-state', (d) => _onRoomState(RoomState.fromJson(d as Map)));
    s.on('peers', (d) {
      for (final id in d as List) {
        mesh?.connectTo(id as String);
      }
    });
    s.on('signal', (d) => mesh?.handleSignal((d as Map)['from'] as String, (d['data'] as Map?) ?? const {}));
    s.on('peer-left', (d) => mesh?.peerLeft((d as Map)['socketId'] as String));
    s.on('chat', (d) {
      final m = d as Map;
      _addChat(ChatMsg(
          text: m['text'] as String,
          name: m['name'] as String?,
          color: m['color'] as String?,
          system: m['system'] == true));
    });
    s.on('err', (d) => _addChat(ChatMsg(text: '$d', system: true)));
    s.connect();

    final err = await done.future.timeout(const Duration(seconds: 75),
        onTimeout: () => 'Could not reach the server at $serverUrl. Check your internet and the server address.');
    if (err != null) await leave();
    return err;
  }

  Future<MediaStream?> _getMedia(bool video, bool audio) async {
    if (!video && !audio) return null;
    final audioC = {'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true};
    final videoC = {'facingMode': 'user', 'width': 640, 'height': 480, 'frameRate': 15};
    try {
      return await navigator.mediaDevices.getUserMedia({'audio': audio ? audioC : false, 'video': video ? videoC : false});
    } catch (e) {
      debugPrint('getUserMedia failed: $e');
      if (video && audio) {
        try {
          return await navigator.mediaDevices.getUserMedia({'audio': audioC, 'video': false});
        } catch (_) {}
      }
      return null;
    }
  }

  /* ---------- state updates ---------- */

  void _onRoomState(RoomState s) {
    final prevGame = room?.game;
    final wasMyTurn = isMyTurn;
    final wasOver = isOver;
    room = s;
    final g = s.game;
    if (g == null) {
      stopAnimations();
      _lastMoveSeq = 0;
      _lastRollSeq = 0;
    } else if (prevGame == null) {
      stopAnimations();
      display = cloneTokens(g.tokens);
      _lastMoveSeq = g.lastMove?.seq ?? 0;
      _lastRollSeq = g.rollSeq;
      diceFace = g.dice ?? 6;
    } else {
      final m = g.lastMove;
      if (m != null && m.seq != _lastMoveSeq) {
        _lastMoveSeq = m.seq;
        animateMove(m, g.tokens);
      } else if (!animating) {
        display = cloneTokens(g.tokens);
      }
      if (g.rollSeq != _lastRollSeq) {
        _lastRollSeq = g.rollSeq;
        animateDice(g.dice ?? 1);
      }
    }
    if (!wasMyTurn && isMyTurn) {
      Sfx.play(Snd.turn, volume: 0.7);
      Sfx.haptic();
    }
    if (!wasOver && isOver) Sfx.play(Snd.win);
    safeNotify();
  }

  void _addChat(ChatMsg m) {
    chat.add(m);
    if (chat.length > 200) chat.removeAt(0);
    if (!chatOpen && !m.system) unreadChat++;
    safeNotify();
  }

  /* ---------- actions ---------- */

  void start() => _socket?.emit('start');
  void restart() => _socket?.emit('restart');

  void sendChat(String text) {
    if (text.trim().isNotEmpty) _socket?.emit('chat', {'text': text.trim()});
  }

  void markChatRead(bool open) {
    chatOpen = open;
    if (open) unreadChat = 0;
    safeNotify();
  }

  bool get hasMic => localStream?.getAudioTracks().isNotEmpty ?? false;
  bool get hasCam => localStream?.getVideoTracks().isNotEmpty ?? false;

  void toggleMic() {
    if (!hasMic) return;
    micOn = !micOn;
    for (final t in localStream!.getAudioTracks()) {
      t.enabled = micOn;
    }
    _sendMediaState();
    safeNotify();
  }

  void toggleCam() {
    if (!hasCam) return;
    camOn = !camOn;
    for (final t in localStream!.getVideoTracks()) {
      t.enabled = camOn;
    }
    _sendMediaState();
    safeNotify();
  }

  Future<void> switchCamera() async {
    if (hasCam) await Helper.switchCamera(localStream!.getVideoTracks().first);
  }

  void _sendMediaState() => _socket?.emit('media-state', {'mic': micOn, 'cam': camOn});

  Future<void> leave() async {
    if (_left) return;
    _left = true;
    stopAnimations();
    _socket?.dispose();
    _socket = null;
    final m = mesh;
    mesh = null;
    m?.onChanged = null;
    if (m != null) {
      await m.dispose();
    } else {
      for (final t in localStream?.getTracks() ?? <MediaStreamTrack>[]) {
        await t.stop();
      }
      await localStream?.dispose();
    }
    localStream = null;
  }
}
