import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'game_client.dart';
import 'ludo_board.dart';

/// One person's camera (or their avatar when the camera is off).
class VideoTile extends StatefulWidget {
  const VideoTile({
    super.key,
    required this.stream,
    required this.name,
    required this.color,
    required this.showVideo,
    required this.mic,
    this.mirror = false,
    this.isTurn = false,
    this.status,
    this.avatar,
    this.compact = false,
  });

  final MediaStream? stream;
  final String name;
  final String? color, avatar;
  final bool showVideo, mic, mirror, isTurn, compact;
  final String? status;

  @override
  State<VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<VideoTile> {
  final _renderer = RTCVideoRenderer();
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _renderer.initialize().then((_) {
      if (!mounted) return;
      _renderer.srcObject = widget.stream;
      setState(() => _ready = true);
    });
  }

  @override
  void didUpdateWidget(VideoTile old) {
    super.didUpdateWidget(old);
    if (_ready && old.stream != widget.stream) _renderer.srcObject = widget.stream;
  }

  @override
  void dispose() {
    if (_ready) _renderer.srcObject = null;
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = playerColor(widget.color);
    final hasVideo = _ready && widget.showVideo && widget.stream != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: widget.color == null ? [Colors.white24, Colors.white10] : [Color.lerp(col, Colors.white, .3)!, col],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(widget.compact ? 16 : 14),
        border: Border.all(color: widget.isTurn ? Colors.white : Colors.white54, width: widget.isTurn ? 4 : 2.5),
        boxShadow: [
          const BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3)),
          if (widget.isTurn) BoxShadow(color: col.withValues(alpha: 0.8), blurRadius: 16, spreadRadius: 2),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasVideo)
            RTCVideoView(_renderer, mirror: widget.mirror, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
          else
            Center(
              child: Text(
                widget.avatar ?? (widget.name.isEmpty ? '?' : widget.name.characters.first.toUpperCase()),
                style: TextStyle(fontSize: widget.compact ? 34 : 30, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          if (!widget.mic)
            const Positioned(
              left: 4,
              bottom: 4,
              child: CircleAvatar(
                radius: 10,
                backgroundColor: Colors.black54,
                child: Icon(Icons.mic_off, size: 13, color: Color(0xFFFF8A80)),
              ),
            ),
          if (widget.status != null)
            Positioned(
              top: 3,
              right: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(6)),
                child: Text(widget.status!, style: const TextStyle(fontSize: 9, color: Colors.white70)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Chat messages + input box.
class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, required this.client});
  final GameClient client;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _input = TextEditingController();

  void _send() {
    widget.client.sendChat(_input.text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.client,
      builder: (context, _) {
        final msgs = widget.client.chat.reversed.toList();
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'CHAT',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white, letterSpacing: 2),
              ),
            ),
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (_, i) {
                  final m = msgs[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: m.system
                        ? Text(
                            m.text,
                            style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic, fontSize: 13),
                          )
                        : Text.rich(
                            TextSpan(
                              style: const TextStyle(color: Colors.white),
                              children: [
                                TextSpan(
                                  text: '${m.name}: ',
                                  style: TextStyle(fontWeight: FontWeight.w800, color: m.color == null ? Colors.white : playerColor(m.color)),
                                ),
                                TextSpan(text: m.text),
                              ],
                            ),
                          ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      maxLength: 300,
                      style: const TextStyle(color: Colors.white),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Say something…',
                        counterText: '',
                        isDense: true,
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _send,
                    icon: const Icon(Icons.send, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
