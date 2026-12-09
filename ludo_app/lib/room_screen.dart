import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'core/ads.dart';
import 'core/settings.dart';
import 'game_client.dart';
import 'ludo/ludo_controller.dart';
import 'ludo/ludo_table.dart';
import 'ludo_board.dart';
import 'ui/common.dart';
import 'widgets.dart';

/// Online game room: Ludo table where each player's corner shows their live video.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key, required this.client});
  final GameClient client;

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  GameClient get c => widget.client;

  /// Whether a game finished while we were here (the lobby may then show an ad).
  bool _sawGameOver = false;

  @override
  void initState() {
    super.initState();
    Ads.enterGame(); // no ads during a call
    Sfx.suppressMusic(true); // keep the call audio clear
  }

  @override
  void dispose() {
    Ads.leaveGame();
    Sfx.suppressMusic(false);
    c.leave().then((_) => c.dispose());
    super.dispose();
  }

  Future<void> _leave() async {
    if (await confirmExit(context, message: 'Leave the room? You can rejoin with the same code.') && mounted) {
      Navigator.of(context).pop(_sawGameOver);
    }
  }

  void _copyCode() {
    final code = c.room?.code;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Room code $code copied — send it to your friends!')));
  }

  void _openChat() {
    c.markChatRead(true);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF2E1D86),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.55,
          child: ChatPanel(client: c),
        ),
      ),
    ).whenComplete(() => c.markChatRead(false));
  }

  /* ---------- video ---------- */

  Widget _videoFor(Player p, {double? size, bool isTurn = false}) {
    final isMe = p.id == c.playerId;
    if (isMe) {
      return VideoTile(
        key: const ValueKey('local'),
        stream: c.localStream,
        name: 'You',
        color: p.color,
        showVideo: c.camOn,
        mic: c.micOn,
        mirror: true,
        isTurn: isTurn,
        avatar: p.avatar,
        compact: size != null,
      );
    }
    if (!p.connected || p.socketId == null) {
      return VideoTile(
        key: ValueKey('off-${p.id}'),
        stream: null,
        name: p.name,
        color: p.color,
        showVideo: false,
        mic: false,
        status: 'Offline',
        avatar: p.avatar,
        compact: size != null,
      );
    }
    final stream = c.mesh?.remoteStreams[p.socketId];
    final st = c.mesh?.states[p.socketId];
    return VideoTile(
      key: ValueKey('peer-${p.socketId}'),
      stream: stream,
      name: p.name,
      color: p.color,
      showVideo: p.cam && stream != null && stream.getVideoTracks().isNotEmpty,
      mic: p.mic,
      isTurn: isTurn,
      avatar: p.avatar,
      compact: size != null,
      status: st == RTCPeerConnectionState.RTCPeerConnectionStateConnected
          ? null
          : (st == RTCPeerConnectionState.RTCPeerConnectionStateFailed ? 'No video' : '…'),
    );
  }

  Widget? _seatVideo(Seat seat, double size, bool active) {
    final p = c.room?.players.where((x) => x.id == seat.id).firstOrNull;
    if (p == null) return null;
    return SizedBox(
      width: size,
      height: size,
      child: _videoFor(p, size: size, isTurn: active),
    );
  }

  /* ---------- overlays ---------- */

  Widget? _overlay() {
    final status = c.room?.status;
    if (status == 'lobby') return _dim(_lobbyCard());
    if (status == 'over') {
      _sawGameOver = true;
      return _dim(_resultsCard());
    }
    return null;
  }

  Widget _dim(Widget child) => Container(
    color: Colors.black.withValues(alpha: 0.6),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(10),
    child: SingleChildScrollView(child: child),
  );

  Widget _lobbyCard() {
    final players = c.room?.players ?? <Player>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'SHARE THIS CODE',
          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800),
        ),
        GestureDetector(onTap: _copyCode, child: OutlinedTitle(c.room?.code ?? '', size: 40)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final p in players)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 74, height: 74, child: _videoFor(p, size: 74)),
                  const SizedBox(height: 3),
                  Text(
                    '${p.id == c.room?.hostId ? '👑 ' : ''}${p.name}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Players ${players.length}/4',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (c.isHost)
          SizedBox(
            width: 220,
            child: GlossyButton(
              label: players.length >= 2 ? 'START GAME' : 'WAITING…',
              height: 52,
              fontSize: 18,
              onTap: players.length >= 2 ? c.start : null,
            ),
          )
        else
          const Text('Waiting for the host to start…', style: TextStyle(color: Colors.white70)),
      ],
    );
  }

  Widget _resultsCard() {
    final g = c.game;
    const medals = ['🥇', '🥈', '🥉', '🏅'];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('🏆', style: TextStyle(fontSize: 50)),
        const OutlinedTitle('GAME OVER', size: 30),
        const SizedBox(height: 10),
        for (var i = 0; i < (g?.finished.length ?? 0); i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(medals[i], style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                CircleAvatar(radius: 7, backgroundColor: playerColor(g!.finished[i])),
                const SizedBox(width: 6),
                Text(
                  c.playerOfColor(g.finished[i])?.name ?? g.finished[i],
                  style: const TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (c.isHost)
          SizedBox(
            width: 220,
            child: GlossyButton(label: 'PLAY AGAIN', height: 52, fontSize: 18, onTap: c.restart),
          )
        else
          const Text('Waiting for the host…', style: TextStyle(color: Colors.white70)),
      ],
    );
  }

  /* ---------- build ---------- */

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        body: GameBackground(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: c,
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Row(
                      children: [
                        RoundIconButton(icon: Icons.logout, onTap: _leave),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _copyCode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)),
                            child: Row(
                              children: [
                                Text(
                                  'Room ${c.room?.code ?? ''}',
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.5),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.copy, size: 16, color: Colors.white70),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (!c.connected)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Text(
                              'Reconnecting…',
                              style: TextStyle(color: Color(0xFFFFB3B3), fontWeight: FontWeight.w700),
                            ),
                          ),
                        RoundIconButton(icon: Icons.chat_bubble, onTap: _openChat, badge: c.unreadChat),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: LudoTable(controller: c, avatarSize: 74, avatarBuilder: _seatVideo, boardOverlay: _overlay()),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _mediaButton(c.micOn ? Icons.mic : Icons.mic_off, c.micOn, c.hasMic ? c.toggleMic : null),
                        const SizedBox(width: 14),
                        _mediaButton(c.camOn ? Icons.videocam : Icons.videocam_off, c.camOn, c.hasCam ? c.toggleCam : null),
                        const SizedBox(width: 14),
                        _mediaButton(Icons.cameraswitch, true, c.hasCam && c.camOn ? c.switchCamera : null),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mediaButton(IconData icon, bool on, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: onTap == null ? Colors.white10 : (on ? Colors.white24 : const Color(0xFFE74C3C)),
          border: Border.all(color: Colors.white30, width: 2),
        ),
        child: Icon(icon, color: onTap == null ? Colors.white30 : Colors.white),
      ),
    );
  }
}
