# Flutter & Serverpod project

This project is a Flutter app (frontend) backed by a Serverpod server (backend). Always build the app's backend with Serverpod.

The server and Flutter app run under the Serverpod runner, a background process per server package. The user attaches to it with `serverpod start`. There is no need to check if the server is running: make the changes and call the `serverpod` MCP tools as needed. If the server is not running, an informative error message will be received from the MCP server. Then call `tail_runner_logs` to learn whether it is still starting or why it stopped. If nothing is running, start it with `serverpod runner start` in `togetherdraw_server`, which returns once the server is up and leaves it running for the user to attach to. If it fails, fix the cause it reports (a build error, a port held by another process, Docker) instead of retrying; only a `serverpod runner start` your shell killed on a timeout is run again, since the runner keeps starting. Flutter apps declared with `auto_launch` launch once the user attaches; launch any app before that with the MCP tool `spawn_flutter_app`. Leave the runner running, and run `serverpod runner stop` only when asked.

While running, the runner watches for file changes to run incremental code generation and hot reload both the server and the Flutter app. `serverpod runner status` prints its state and the server addresses, which are not always the configured ports when another Serverpod runner on the machine holds them.

Calling `serverpod generate` directly is not needed, but might be useful to troubleshoot when an incremental generation fails.

ALWAYS use the MCP server instead of the command line for the tasks below. The `serverpod runner` commands are the exception: they manage the stack itself. Use the MCP server to:

- `tail_server_logs` to read logs from the server.
- `tail_runner_logs` to read the output of the runner itself (code generation, compilation, Docker, raw server output). The only tool that also works while the server is starting or after it stopped.
- `tail_flutter_logs` to read the raw stdout/stderr of the Flutter app.
- `hot_reload` / `hot_restart` to reload or restart the server and the Flutter app. ALWAYS call `hot_restart` after doing changes in the Flutter app that may not work with normal hot reload (which is automatically applied).
- `spawn_flutter_app` to start a Flutter app declared under `serverpod: flutter_apps:` in the server `pubspec.yaml`.
- `get_flutter_app_dtd` (Dart tooling daemon) for connecting to the app through the `dart` MCP.

NEVER edit generated code. The server's `lib/src/generated/` directory and the whole `togetherdraw_client` package are rewritten by the code generator. Change the `.spy.yaml` models, the endpoints, or `lib/server.dart` instead.

Only when the MCP is not available or `serverpod runner start` cannot bring the server up, fall back to the CLI in the server package:

- `serverpod generate` to regenerate the client and the generated server code.

Checklist after doing changes, in this order:

- `dart analyze` (CLI)
- `dart format` (CLI)
- Do `serverpod` MCP `hot_restart` if required (hot reload is done automatically). Will also hot restart Flutter app
- Run tests, if applicable (`dart test` in the server package)
- Check `serverpod` MCP `tail_server_logs` and `tail_flutter_logs` for any issues.

If the user asks you to test the app:

1. Use `get_flutter_app_dtd` (`serverpod` MCP) to get the Flutter app's DTD
2. Pass the DTD to `connect_dart_tooling_daemon` (`dart` MCP) to connect to the app
3. Use `flutter_driver` (`dart` MCP) to navigate through the app

The app is launched from `togetherdraw_flutter/lib/driver.dart`, which starts the Flutter driver extension with text entry emulation turned off so the app stays usable by hand. To let the driver type, set `enableTextEntryEmulation: true` there and `hot_restart` the app.

## About TogetherDraw

TogetherDraw is a no-signup, same-room party drawing game. Players join a room code with a nickname and a server-issued token; the server is the single source of truth for rooms, turns, timers, words, guesses and scores.

- **Server (`togetherdraw_server`, Serverpod 4.2.0)**: protocol models are `.spy.yaml` files in `lib/src/models/`; code generation rewrites `lib/src/generated/`, `togetherdraw_client/` and `test/integration/test_tools/`. Realtime delivery uses Serverpod streaming methods (`watchRoom`) with sequence-numbered `RoomEvent`s and viewer-aware `RoomSnapshot`s. Game logic lives in `lib/src/rooms/room_service.dart`, `room_endpoint.dart` and `room_rules.dart`; round helpers (scoring, guess normalisation, profanity masking, word list, PNG validation) live in `lib/src/round/`. Drawing accuracy is judged on-device by a pure-Dart Quick, Draw!-trained MLP (`assets/quickdraw_model.bin`) behind `DrawingScorer` / `DrawingScoringService` (blank-canvas gate, 10 s timeout with one retry, neutral fallback, per-room cache and call cap); the 300-word list with categories and difficulty is `assets/words.json`.
- **Game modes**: `sharedCanvas` is a live shared canvas; `soloCanvasAi` gives each phone a private canvas, a 5 s PNG upload window at the deadline, server scoring and a lowest-to-highest gallery; `pickAndGuess` is turn-based draw-and-guess with three private word offers per drawer, server-side guess normalisation, rate limiting and reveal.
- **Flutter app (`togetherdraw_flutter`)**: `lib/realtime/room_realtime_client.dart` replays server events onto observable state; `lib/realtime/room_realtime_transport.dart` wraps the generated client. Screens are `lib/game/mode1_game_screen.dart`, `mode2_game_screen.dart` and `mode3_game_screen.dart`, with shared widgets in `lib/game/shared_canvas.dart` and `lib/drawing/drawing_canvas.dart`.
- **Tests**: `dart test` in `togetherdraw_server` (unit + Serverpod integration tests, no external services needed); `flutter test` in `togetherdraw_flutter` (drawing, realtime client, game client and widget tests). Run `dart analyze` / `flutter analyze`, and `dart format` after edits. Use `flutter test test/game/mode3_client_test.dart` or `test/game/mode3_ui_test.dart` for quick Mode 3 feedback.
- **Hard rules**: never hand-edit generated files; do not add packages without asking; do not add unspecified features (no chat, accounts, email, friends, ads or global leaderboards); keep secrets (pick-and-guess words and guess text) out of broadcast events.
