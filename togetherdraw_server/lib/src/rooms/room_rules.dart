/// Room rules enforced by the server.
const int maxPlayersPerRoom = 12;

/// The only round durations the server accepts, in seconds.
const Set<int> allowedRoundDurations = {60, 90, 120, 150, 180};

const int maxNicknameLength = 16;

/// A room with no successful activity for this long is expired.
const Duration roomInactivityTimeout = Duration(minutes: 30);

/// How often the background sweeper looks for expired rooms.
const Duration roomSweepInterval = Duration(minutes: 1);

/// How often the server broadcasts `TimerSync` while a round is running.
const Duration roomTimerSyncInterval = Duration(seconds: 1);

/// Network-delay grace after the round deadline during which late stroke
/// batches, undos and clears are still accepted. Once it has passed the
/// canvas is frozen: the round is finalized and late changes are rejected
/// with `roundClosed`.
const Duration roundGracePeriod = Duration(milliseconds: 500);

/// Maximum raw points accepted in a single stroke batch.
const int maxStrokePointsPerBatch = 20;

/// Maximum raw points accepted in one stroke.
const int maxStrokePoints = 10000;

/// Maximum accepted stroke width, as a fraction of the canvas side.
const double maxStrokeWidth = 0.1;

/// Maximum length of a client-generated stroke id.
const int maxStrokeIdLength = 64;

/// How long Mode 2 players have after the round deadline to upload their PNG.
const Duration soloUploadWindow = Duration(seconds: 5);

/// Maximum accepted Mode 2 uploaded PNG size (256 KiB), matching the Flutter
/// `DrawingCanvasConfig.defaultMaxPngBytes` export cap.
const int maxSoloPngBytes = 256 * 1024;

/// How long a pick-and-guess drawer has to choose one of the three words.
const Duration pickChoiceWindow = Duration(seconds: 15);

/// How long the revealed word and scores stay on screen before the next turn.
const Duration pickRevealDuration = Duration(seconds: 5);

/// Allowed number of pick-and-guess cycles chosen by the host.
const int minPickCycles = 1;
const int maxPickCycles = 3;

/// Maximum length of a submitted guess in characters.
const int maxGuessLength = 200;

/// Minimum time between two accepted guesses from the same player.
const Duration guessRateLimitWindow = Duration(seconds: 1);

/// Number of words offered privately to the drawer each turn.
const int pickWordChoicesPerTurn = 3;

/// Maximum length of a single scoring comment sent to clients.
const int maxScoringCommentLength = 80;

/// Timeout for one drawing-scoring attempt (before one retry).
const Duration drawingScoringTimeout = Duration(seconds: 10);

/// Maximum scorer calls (including retries) allowed for one room.
const int maxDrawingScoringCallsPerRoom = 24;

/// Maximum distinct cached scoring results kept for one room.
const int maxDrawingScoringCacheEntriesPerRoom = 24;

/// Channel carrying all `RoomEvent`s for one room code.
String roomChannel(String code) => 'togetherdraw.room.$code';

/// Join attempts allowed per client IP within [joinRateLimitWindow].
const int maxJoinAttemptsPerWindow = 20;
const Duration joinRateLimitWindow = Duration(seconds: 60);
