/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;
import 'game_mode.dart' as _idsugxt8;
import 'player.dart' as _imuqra0a;
import 'room.dart' as _ieflxecy;
import 'room_error_code.dart' as _irqiw4zg;
import 'room_event.dart' as _iruib8ha;
import 'room_exception.dart' as _izjkwir9;
import 'room_phase.dart' as _ih14k0ra;
import 'room_session.dart' as _izjhgoj0;
export 'game_mode.dart';
export 'player.dart';
export 'room.dart';
export 'room_error_code.dart';
export 'room_event.dart';
export 'room_exception.dart';
export 'room_phase.dart';
export 'room_session.dart';

class Protocol extends _is.DatabaseSerializationManager
    implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _is.ProtocolDeserialization get deserializationMetadata =>
      _is.ProtocolDeserialization.cached(
        this,
        types: const [
          _is.getType<_iruib8ha.GameEnded>,
          _is.getType<_idsugxt8.GameMode>,
          _is.getType<_iruib8ha.GameStarted>,
          _is.getType<_iruib8ha.ModeChanged>,
          _is.getType<_imuqra0a.Player>,
          _is.getType<_iruib8ha.PlayerJoined>,
          _is.getType<_iruib8ha.PlayerKicked>,
          _is.getType<_ieflxecy.Room>,
          _is.getType<_iruib8ha.RoomEnded>,
          _is.getType<_irqiw4zg.RoomErrorCode>,
          _is.getType<_iruib8ha.RoomSnapshot>,
          _is.getType<_iruib8ha.TimerSync>,
          _is.getType<_izjkwir9.RoomException>,
          _is.getType<_ih14k0ra.RoomPhase>,
          _is.getType<_izjhgoj0.RoomSession>,
          _is.getType<_iruib8ha.GameEnded?>,
          _is.getType<_idsugxt8.GameMode?>,
          _is.getType<_iruib8ha.GameStarted?>,
          _is.getType<_iruib8ha.ModeChanged?>,
          _is.getType<_imuqra0a.Player?>,
          _is.getType<_iruib8ha.PlayerJoined?>,
          _is.getType<_iruib8ha.PlayerKicked?>,
          _is.getType<_ieflxecy.Room?>,
          _is.getType<_iruib8ha.RoomEnded?>,
          _is.getType<_irqiw4zg.RoomErrorCode?>,
          _is.getType<_iruib8ha.RoomSnapshot?>,
          _is.getType<_iruib8ha.TimerSync?>,
          _is.getType<_izjkwir9.RoomException?>,
          _is.getType<_ih14k0ra.RoomPhase?>,
          _is.getType<_izjhgoj0.RoomSession?>,
          _is.getType<List<_imuqra0a.Player>>,
        ],
        modules: const [_isp.Protocol.new],
        classNames: const [
          'GameEnded',
          'GameMode',
          'GameStarted',
          'ModeChanged',
          'Player',
          'PlayerJoined',
          'PlayerKicked',
          'Room',
          'RoomEnded',
          'RoomErrorCode',
          'RoomSnapshot',
          'TimerSync',
          'RoomException',
          'RoomPhase',
          'RoomSession',
        ],
      );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._isp.Protocol.targetTableDefinitions,
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _is.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(
    dynamic data, [
    Type? t,
  ]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _iruib8ha.GameEnded) {
      return _iruib8ha.GameEnded.fromJson(data) as T;
    }
    if (t == _idsugxt8.GameMode) {
      return _idsugxt8.GameMode.fromJson(data) as T;
    }
    if (t == _iruib8ha.GameStarted) {
      return _iruib8ha.GameStarted.fromJson(data) as T;
    }
    if (t == _iruib8ha.ModeChanged) {
      return _iruib8ha.ModeChanged.fromJson(data) as T;
    }
    if (t == _imuqra0a.Player) {
      return _imuqra0a.Player.fromJson(data) as T;
    }
    if (t == _iruib8ha.PlayerJoined) {
      return _iruib8ha.PlayerJoined.fromJson(data) as T;
    }
    if (t == _iruib8ha.PlayerKicked) {
      return _iruib8ha.PlayerKicked.fromJson(data) as T;
    }
    if (t == _ieflxecy.Room) {
      return _ieflxecy.Room.fromJson(data) as T;
    }
    if (t == _iruib8ha.RoomEnded) {
      return _iruib8ha.RoomEnded.fromJson(data) as T;
    }
    if (t == _irqiw4zg.RoomErrorCode) {
      return _irqiw4zg.RoomErrorCode.fromJson(data) as T;
    }
    if (t == _iruib8ha.RoomSnapshot) {
      return _iruib8ha.RoomSnapshot.fromJson(data) as T;
    }
    if (t == _iruib8ha.TimerSync) {
      return _iruib8ha.TimerSync.fromJson(data) as T;
    }
    if (t == _izjkwir9.RoomException) {
      return _izjkwir9.RoomException.fromJson(data) as T;
    }
    if (t == _ih14k0ra.RoomPhase) {
      return _ih14k0ra.RoomPhase.fromJson(data) as T;
    }
    if (t == _izjhgoj0.RoomSession) {
      return _izjhgoj0.RoomSession.fromJson(data) as T;
    }
    if (t == _is.getType<_iruib8ha.GameEnded?>()) {
      return (data != null ? _iruib8ha.GameEnded.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_idsugxt8.GameMode?>()) {
      return (data != null ? _idsugxt8.GameMode.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.GameStarted?>()) {
      return (data != null ? _iruib8ha.GameStarted.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.ModeChanged?>()) {
      return (data != null ? _iruib8ha.ModeChanged.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imuqra0a.Player?>()) {
      return (data != null ? _imuqra0a.Player.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.PlayerJoined?>()) {
      return (data != null ? _iruib8ha.PlayerJoined.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.PlayerKicked?>()) {
      return (data != null ? _iruib8ha.PlayerKicked.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ieflxecy.Room?>()) {
      return (data != null ? _ieflxecy.Room.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.RoomEnded?>()) {
      return (data != null ? _iruib8ha.RoomEnded.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irqiw4zg.RoomErrorCode?>()) {
      return (data != null ? _irqiw4zg.RoomErrorCode.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iruib8ha.RoomSnapshot?>()) {
      return (data != null ? _iruib8ha.RoomSnapshot.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iruib8ha.TimerSync?>()) {
      return (data != null ? _iruib8ha.TimerSync.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izjkwir9.RoomException?>()) {
      return (data != null ? _izjkwir9.RoomException.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ih14k0ra.RoomPhase?>()) {
      return (data != null ? _ih14k0ra.RoomPhase.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izjhgoj0.RoomSession?>()) {
      return (data != null ? _izjhgoj0.RoomSession.fromJson(data) : null) as T;
    }
    if (t == List<_imuqra0a.Player>) {
      return (data as List)
              .map((e) => deserialize<_imuqra0a.Player>(e))
              .toList()
          as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _is.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _iruib8ha.GameEnded => 'GameEnded',
      _idsugxt8.GameMode => 'GameMode',
      _iruib8ha.GameStarted => 'GameStarted',
      _iruib8ha.ModeChanged => 'ModeChanged',
      _imuqra0a.Player => 'Player',
      _iruib8ha.PlayerJoined => 'PlayerJoined',
      _iruib8ha.PlayerKicked => 'PlayerKicked',
      _ieflxecy.Room => 'Room',
      _iruib8ha.RoomEnded => 'RoomEnded',
      _irqiw4zg.RoomErrorCode => 'RoomErrorCode',
      _iruib8ha.RoomSnapshot => 'RoomSnapshot',
      _iruib8ha.TimerSync => 'TimerSync',
      _izjkwir9.RoomException => 'RoomException',
      _ih14k0ra.RoomPhase => 'RoomPhase',
      _izjhgoj0.RoomSession => 'RoomSession',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst(
        'togetherdraw.',
        '',
      );
    }

    switch (data) {
      case _iruib8ha.GameEnded():
        return 'GameEnded';
      case _idsugxt8.GameMode():
        return 'GameMode';
      case _iruib8ha.GameStarted():
        return 'GameStarted';
      case _iruib8ha.ModeChanged():
        return 'ModeChanged';
      case _imuqra0a.Player():
        return 'Player';
      case _iruib8ha.PlayerJoined():
        return 'PlayerJoined';
      case _iruib8ha.PlayerKicked():
        return 'PlayerKicked';
      case _ieflxecy.Room():
        return 'Room';
      case _iruib8ha.RoomEnded():
        return 'RoomEnded';
      case _irqiw4zg.RoomErrorCode():
        return 'RoomErrorCode';
      case _iruib8ha.RoomSnapshot():
        return 'RoomSnapshot';
      case _iruib8ha.TimerSync():
        return 'TimerSync';
      case _izjkwir9.RoomException():
        return 'RoomException';
      case _ih14k0ra.RoomPhase():
        return 'RoomPhase';
      case _izjhgoj0.RoomSession():
        return 'RoomSession';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'GameEnded') {
      return deserialize<_iruib8ha.GameEnded>(data['data']);
    }
    if (dataClassName == 'GameMode') {
      return deserialize<_idsugxt8.GameMode>(data['data']);
    }
    if (dataClassName == 'GameStarted') {
      return deserialize<_iruib8ha.GameStarted>(data['data']);
    }
    if (dataClassName == 'ModeChanged') {
      return deserialize<_iruib8ha.ModeChanged>(data['data']);
    }
    if (dataClassName == 'Player') {
      return deserialize<_imuqra0a.Player>(data['data']);
    }
    if (dataClassName == 'PlayerJoined') {
      return deserialize<_iruib8ha.PlayerJoined>(data['data']);
    }
    if (dataClassName == 'PlayerKicked') {
      return deserialize<_iruib8ha.PlayerKicked>(data['data']);
    }
    if (dataClassName == 'Room') {
      return deserialize<_ieflxecy.Room>(data['data']);
    }
    if (dataClassName == 'RoomEnded') {
      return deserialize<_iruib8ha.RoomEnded>(data['data']);
    }
    if (dataClassName == 'RoomErrorCode') {
      return deserialize<_irqiw4zg.RoomErrorCode>(data['data']);
    }
    if (dataClassName == 'RoomSnapshot') {
      return deserialize<_iruib8ha.RoomSnapshot>(data['data']);
    }
    if (dataClassName == 'TimerSync') {
      return deserialize<_iruib8ha.TimerSync>(data['data']);
    }
    if (dataClassName == 'RoomException') {
      return deserialize<_izjkwir9.RoomException>(data['data']);
    }
    if (dataClassName == 'RoomPhase') {
      return deserialize<_ih14k0ra.RoomPhase>(data['data']);
    }
    if (dataClassName == 'RoomSession') {
      return deserialize<_izjhgoj0.RoomSession>(data['data']);
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
      });
    }
    return super.deserializeByClassName(data);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

  @override
  String getModuleName() => 'togetherdraw';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    try {
      return _isp.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
