import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

typedef SignalSender = void Function(String to, Map<String, dynamic> data);

/// Full-mesh WebRTC: every player has a direct audio/video connection to every
/// other player (fine for up to 4 people). Signalling goes through the game server.
///
/// The player who joins later sends the offers, so two players never call each
/// other at the same time.
class RtcMesh {
  RtcMesh({required this.send, required this.iceServers, this.localStream});

  final SignalSender send;
  final List<dynamic> iceServers;
  final MediaStream? localStream;

  final Map<String, RTCPeerConnection> _pcs = {};
  final Map<String, List<RTCIceCandidate>> _pending = {};
  final Set<String> _remoteSet = {};
  final Map<String, MediaStream> remoteStreams = {};
  final Map<String, RTCPeerConnectionState> states = {};
  Future<void> _queue = Future.value();
  bool _disposed = false;

  VoidCallback? onChanged;

  void _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) => _disposed ? null : job()).catchError((Object e) {
      debugPrint('rtc error: $e');
    });
  }

  /// Call a peer that was already in the room when we joined.
  void connectTo(String peerId) => _enqueue(() async {
        final pc = await _create(peerId);
        await _addLocal(pc, initiator: true);
        final offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
        send(peerId, {
          'sdp': {'type': offer.type, 'sdp': offer.sdp}
        });
      });

  void handleSignal(String from, Map data) => _enqueue(() => _signal(from, data));

  void peerLeft(String peerId) => _enqueue(() => _close(peerId));

  void closeAll() => _enqueue(() async {
        for (final id in _pcs.keys.toList()) {
          await _close(id);
        }
      });

  Future<void> dispose() async {
    _disposed = true;
    for (final id in _pcs.keys.toList()) {
      await _close(id, notify: false);
    }
    for (final t in localStream?.getTracks() ?? <MediaStreamTrack>[]) {
      await t.stop();
    }
    await localStream?.dispose();
  }

  Future<RTCPeerConnection> _create(String id) async {
    await _close(id, notify: false);
    final pc = await createPeerConnection({'iceServers': iceServers, 'sdpSemantics': 'unified-plan'});
    _pcs[id] = pc;
    pc.onIceCandidate = (c) {
      if (_pcs[id] != pc || c.candidate == null) return;
      send(id, {
        'candidate': {'candidate': c.candidate, 'sdpMid': c.sdpMid, 'sdpMLineIndex': c.sdpMLineIndex}
      });
    };
    pc.onTrack = (e) async {
      if (_pcs[id] != pc) return;
      if (e.streams.isNotEmpty) {
        remoteStreams[id] = e.streams.first;
      } else {
        final s = remoteStreams[id] ?? await createLocalMediaStream('remote_$id');
        await s.addTrack(e.track);
        remoteStreams[id] = s;
      }
      onChanged?.call();
    };
    pc.onConnectionState = (s) {
      if (_pcs[id] != pc) return;
      states[id] = s;
      onChanged?.call();
    };
    return pc;
  }

  Future<void> _addLocal(RTCPeerConnection pc, {required bool initiator}) async {
    final local = localStream;
    final tracks = local?.getTracks() ?? <MediaStreamTrack>[];
    for (final t in tracks) {
      await pc.addTrack(t, local!);
    }
    if (!initiator) return;
    // No camera/mic of our own? Still ask to receive the other player's.
    if (!tracks.any((t) => t.kind == 'audio')) {
      await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeAudio,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly));
    }
    if (!tracks.any((t) => t.kind == 'video')) {
      await pc.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
          init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly));
    }
  }

  Future<void> _signal(String from, Map data) async {
    final sdp = data['sdp'];
    final cand = data['candidate'];
    if (sdp is Map) {
      final desc = RTCSessionDescription(sdp['sdp'] as String?, sdp['type'] as String?);
      if (desc.type == 'offer') {
        final pc = await _create(from);
        await pc.setRemoteDescription(desc);
        _remoteSet.add(from);
        await _addLocal(pc, initiator: false);
        final answer = await pc.createAnswer();
        await pc.setLocalDescription(answer);
        send(from, {
          'sdp': {'type': answer.type, 'sdp': answer.sdp}
        });
      } else {
        final pc = _pcs[from];
        if (pc == null) return;
        await pc.setRemoteDescription(desc);
        _remoteSet.add(from);
      }
      final pc = _pcs[from]!;
      for (final c in _pending.remove(from) ?? <RTCIceCandidate>[]) {
        await pc.addCandidate(c);
      }
    } else if (cand is Map) {
      final c = RTCIceCandidate(cand['candidate'] as String?, cand['sdpMid'] as String?, cand['sdpMLineIndex'] as int?);
      final pc = _pcs[from];
      if (pc != null && _remoteSet.contains(from)) {
        await pc.addCandidate(c);
      } else {
        _pending.putIfAbsent(from, () => []).add(c);
      }
    }
  }

  Future<void> _close(String id, {bool notify = true}) async {
    final pc = _pcs.remove(id);
    _remoteSet.remove(id);
    _pending.remove(id);
    states.remove(id);
    final hadStream = remoteStreams.remove(id) != null;
    if (pc != null) {
      try {
        await pc.close();
        await pc.dispose();
      } catch (_) {}
    }
    if (notify && (pc != null || hadStream)) onChanged?.call();
  }
}
