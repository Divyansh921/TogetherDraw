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
import 'dart:typed_data' as _idt;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// One player's drawing in the Mode 2 solo-canvas gallery.
abstract class SoloGalleryEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SoloGalleryEntry._({
    required this.playerId,
    required this.nickname,
    required this.score,
    this.imagePng,
    required this.noSubmission,
  });

  factory SoloGalleryEntry({
    required _isc.UuidValue playerId,
    required String nickname,
    required int score,
    _idt.ByteData? imagePng,
    required bool noSubmission,
  }) = _SoloGalleryEntryImpl;

  factory SoloGalleryEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return SoloGalleryEntry(
      playerId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['playerId'],
      ),
      nickname: jsonSerialization['nickname'] as String,
      score: jsonSerialization['score'] as int,
      imagePng: jsonSerialization['imagePng'] == null
          ? null
          : _isc.ByteDataJsonExtension.fromJson(jsonSerialization['imagePng']),
      noSubmission: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['noSubmission'],
      ),
    );
  }

  _isc.UuidValue playerId;

  String nickname;

  /// Server-assigned score 0..100. Missing uploads score 0.
  int score;

  /// Uploaded PNG; null when the player did not submit in time.
  _idt.ByteData? imagePng;

  /// True when the player did not upload within the 5 s window.
  bool noSubmission;

  /// Returns a shallow copy of this [SoloGalleryEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SoloGalleryEntry copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    int? score,
    _idt.ByteData? imagePng,
    bool? noSubmission,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SoloGalleryEntry',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'score': score,
      if (imagePng != null) 'imagePng': imagePng?.toJson(),
      'noSubmission': noSubmission,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SoloGalleryEntry',
      'playerId': playerId.toJson(),
      'nickname': nickname,
      'score': score,
      if (imagePng != null) 'imagePng': imagePng?.toJson(),
      'noSubmission': noSubmission,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SoloGalleryEntryImpl extends SoloGalleryEntry {
  _SoloGalleryEntryImpl({
    required _isc.UuidValue playerId,
    required String nickname,
    required int score,
    _idt.ByteData? imagePng,
    required bool noSubmission,
  }) : super._(
         playerId: playerId,
         nickname: nickname,
         score: score,
         imagePng: imagePng,
         noSubmission: noSubmission,
       );

  /// Returns a shallow copy of this [SoloGalleryEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SoloGalleryEntry copyWith({
    _isc.UuidValue? playerId,
    String? nickname,
    int? score,
    Object? imagePng = _Undefined,
    bool? noSubmission,
  }) {
    return SoloGalleryEntry(
      playerId: playerId ?? this.playerId,
      nickname: nickname ?? this.nickname,
      score: score ?? this.score,
      imagePng: imagePng is _idt.ByteData? ? imagePng : this.imagePng?.clone(),
      noSubmission: noSubmission ?? this.noSubmission,
    );
  }
}
