# Ludo Live — Ludo & Snakes and Ladders with voice & video

```
server/    Node.js game server for online play (rooms, Ludo rules, connects video calls)
ludo_app/  Flutter app (Android + iOS)
tools/     make_sounds.py — generates all game sounds and music
```

## Game modes (main menu)
- **VS Computer** — Ludo against 1–3 bots (offline, no server needed)
- **Pass & Play** — 2–4 friends on one phone (offline)
- **Play Online** — Ludo with voice & video chat (needs the server)
- **Snakes & Ladders** — vs computer or pass & play (offline)

Sound, music and vibration can be switched off in **Settings** (gear on the home screen).
Tap your avatar on the home screen to change your name and avatar.

## 1. Install the app

```
cd ludo_app
flutter build apk --release --split-per-abi
```

Send `ludo_app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` to friends
(WhatsApp / Drive) and install it (allow "install unknown apps").
Or with a phone plugged in: `flutter install`.

## 2. Start the server (only for Play Online)

```
cd server
npm install        # first time only
npm start          # → Ludo Live running at http://localhost:3000
```

## 3. Play online

1. One player taps **Play Online → Create Room** and shares the 5-letter code.
2. Others type the code and tap **Join Room** (2–4 players).
3. The host taps **Start Game**. Each player's corner shows their live video.

Every phone must reach the server address in **Play Online → Server settings**
(default is in `ludo_app/lib/config.dart`).

### Same Wi-Fi
Use `http://<PC's IP>:3000`. If phones can't connect, allow Node.js through
Windows Firewall (Private networks).

### Friends in other places (internet)
Deploy `server/` to a Node host such as Render or Railway (start command
`npm start`), then put its `https://…` address in `lib/config.dart` and rebuild.
Video calls work on most networks with the built-in STUN servers. For players on
strict mobile networks, add a TURN server via the `ICE_SERVERS` environment variable
(see top of `server/server.js`).

## Sounds
All sounds and the music loop are original, synthesised by
`python tools/make_sounds.py ludo_app/assets/sounds`.

## Rules used
**Ludo**
- Roll a **1 or a 6** to bring a token out. Rolling a 6, capturing, or reaching home gives another turn.
- **Lucky roll:** a player with every token still at home who has had nothing to move for 3 turns in a row
  gets a guaranteed 6 on their next roll (shown as "🍀 Lucky 6"). Every other roll is a fair dice.
- Three 6s in a row loses the turn.
- Landing on an opponent sends it back to base — except on star / start squares (safe).
- Exact roll needed to reach home. Play continues until the ranking is decided.

**Snakes & Ladders**
- Ladders take you up, snakes bring you down. A 6 gives another roll (max 2 extra).
- You need the exact number to land on 100. First to 100 wins.
