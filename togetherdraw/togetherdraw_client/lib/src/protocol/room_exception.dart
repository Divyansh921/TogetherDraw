/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'room_error_code.dart' as _irqiw4zg;

/// Serializable rejection raised by the room endpoints.
abstract class RoomException
    implements
        _isc.SerializableException,
        _isc.SerializableModel,
        _isc.ProtocolSerialization {
  RoomException._({
    required this.error,
    required this.message,
    this.retryAfterSeconds,
  });

  factory RoomException({
    required _irqiw4zg.RoomErrorCode error,
    required String message,
    int? retryAfterSeconds,
  }) = _RoomExceptionImpl;

  factory RoomException.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoomException(
      error: _irqiw4zg.RoomErrorCode.fromJson(
        (jsonSerialization['error'] as String),
      ),
      message: jsonSerialization['message'] as String,
      retryAfterSeconds: jsonSerialization['retryAfterSeconds'] as int?,
    );
  }

  _irqiw4zg.RoomErrorCode error;

  String message;

  /// Set only for rateLimited errors.
  int? retryAfterSeconds;

  /// Returns a shallow copy of this [RoomException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoomException copyWith({
    _irqiw4zg.RoomErrorCode? error,
    String? message,
    int? retryAfterSeconds,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoomException',
      'error': error.toJson(),
      'message': message,
      if (retryAfterSeconds != null) 'retryAfterSeconds': retryAfterSeconds,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoomException',
      'error': error.toJson(),
      'message': message,
      if (retryAfterSeconds != null) 'retryAfterSeconds': retryAfterSeconds,
    };
  }

  @override
  String toString() {
    return 'RoomException(error: $error, message: $message, retryAfterSeconds: $retryAfterSeconds)';
  }
}

class _Undefined {}

class _RoomExceptionImpl extends RoomException {
  _RoomExceptionImpl({
    required _irqiw4zg.RoomErrorCode error,
    required String message,
    int? retryAfterSeconds,
  }) : super._(
         error: error,
         message: message,
         retryAfterSeconds: retryAfterSeconds,
       );

  /// Returns a shallow copy of this [RoomException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoomException copyWith({
    _irqiw4zg.RoomErrorCode? error,
    String? message,
    Object? retryAfterSeconds = _Undefined,
  }) {
    return RoomException(
      error: error ?? this.error,
      message: message ?? this.message,
      retryAfterSeconds: retryAfterSeconds is int?
          ? retryAfterSeconds
          : this.retryAfterSeconds,
    );
  }
}
