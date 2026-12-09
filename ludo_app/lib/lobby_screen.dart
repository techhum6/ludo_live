import 'package:flutter/material.dart';

import 'core/ads.dart';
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
  bool _cam = true, _mic = true, _busy = false;
  String? _error;

  Future<void> _enter({String? code}) async {
    final s = AppSettings.I;
    if (code != null && code.isEmpty) return setState(() => _error = 'Enter a room code');
    setState(() {
      _busy = true;
      _error = null;
    });

    final client = GameClient(serverUrl: s.serverUrl, name: s.displayName, avatar: s.avatar, playerId: s.playerId);
    final err = await client.join(code: code?.toUpperCase(), wantVideo: _cam, wantAudio: _mic);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final played = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RoomScreen(client: client)));
    // Only after a finished game, never in the middle of one.
    if (played == true) await Ads.afterGame();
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
                                    'Connecting… this can take up to a minute.',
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
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const AdBanner(),
            ],
          ),
        ),
      ),
    );
  }
}
