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

/// Channel carrying all `RoomEvent`s for one room code.
String roomChannel(String code) => 'togetherdraw.room.$code';

/// Join attempts allowed per client IP within [joinRateLimitWindow].
const int maxJoinAttemptsPerWindow = 20;
const Duration joinRateLimitWindow = Duration(seconds: 60);
