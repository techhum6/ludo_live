import 'package:flutter/material.dart';

import 'core/settings.dart';
import 'game_client.dart';
import 'room_screen.dart';
import 'ui/common.dart';

/// Online: create or join a room (voice + video chat).
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _code = TextEditingController();
  final _server = TextEditingController(text: AppSettings.I.serverUrl);
  bool _cam = true, _mic = true, _busy = false, _showServer = false;
  String? _error;

  Future<void> _enter({String? code}) async {
    final s = AppSettings.I;
    var server = _server.text.trim();
    if (code != null && code.isEmpty) return setState(() => _error = 'Enter a room code');
    if (!server.startsWith('http')) server = 'http://$server';
    while (server.endsWith('/')) {
      server = server.substring(0, server.length - 1);
    }
    s.update(serverUrl: server);
    setState(() {
      _busy = true;
      _error = null;
    });

    final client = GameClient(serverUrl: server, name: s.displayName, avatar: s.avatar, playerId: s.playerId);
    final err = await client.join(code: code?.toUpperCase(), wantVideo: _cam, wantAudio: _mic);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RoomScreen(client: client)));
  }

  @override
  Widget build(BuildContext context) {
    final field = InputDecoration(
      filled: true,
      fillColor: Colors.black26,
      counterText: '',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    RoundIconButton(icon: Icons.arrow_back, onTap: () => Navigator.pop(context)),
                    const Spacer(),
                    const OutlinedTitle('PLAY ONLINE', size: 26),
                    const Spacer(),
                    const SizedBox(width: 46),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: GamePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            '📹 Play with friends and see each other live!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SwitchListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    '📷 Camera',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                  value: _cam,
                                  activeThumbColor: kGold,
                                  onChanged: (v) => setState(() => _cam = v),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SwitchListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    '🎤 Mic',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                  ),
                                  value: _mic,
                                  activeThumbColor: kGold,
                                  onChanged: (v) => setState(() => _mic = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          GlossyButton(label: 'CREATE ROOM', icon: '🏠', height: 62, fontSize: 20, onTap: _busy ? null : () => _enter()),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              '— or join a friend —',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white60),
                            ),
                          ),
                          TextField(
                            controller: _code,
                            maxLength: 6,
                            textAlign: TextAlign.center,
                            textCapitalization: TextCapitalization.characters,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 6, color: Colors.white),
                            decoration: field.copyWith(
                              hintText: 'ROOM CODE',
                              hintStyle: const TextStyle(color: Colors.white38, letterSpacing: 3),
                            ),
                            onSubmitted: (_) => _enter(code: _code.text.trim()),
                          ),
                          const SizedBox(height: 10),
                          GlossyButton(
                            label: 'JOIN ROOM',
                            icon: '🚪',
                            height: 62,
                            fontSize: 20,
                            color: const Color(0xFF2E86DE),
                            onTap: _busy ? null : () => _enter(code: _code.text.trim()),
                          ),
                          if (_busy)
                            const Padding(
                              padding: EdgeInsets.only(top: 14),
                              child: Column(
                                children: [
                                  LinearProgressIndicator(color: kGold),
                                  SizedBox(height: 8),
                                  Text(
                                    'Connecting… if the server was asleep this can take up to a minute.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFFFFB3B3), fontWeight: FontWeight.w700),
                              ),
                            ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            onPressed: () => setState(() => _showServer = !_showServer),
                            icon: const Icon(Icons.dns_outlined, size: 18, color: Colors.white60),
                            label: const Text('Server settings', style: TextStyle(color: Colors.white60)),
                          ),
                          if (_showServer)
                            TextField(
                              controller: _server,
                              keyboardType: TextInputType.url,
                              style: const TextStyle(color: Colors.white),
                              decoration: field.copyWith(
                                labelText: 'Server address',
                                helperText: 'Everyone in a room must use the same server',
                                helperStyle: const TextStyle(color: Colors.white54),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
