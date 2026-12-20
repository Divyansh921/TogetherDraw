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

/// Team result of a finished round.
abstract class RoundResult
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoundResult._({
    required this.score,
    required this.comment,
    required this.imagePng,
    required this.imageWidth,
    required this.imageHeight,
  });

  factory RoundResult({
    required int score,
    required String comment,
    required _idt.ByteData imagePng,
    required int imageWidth,
    required int imageHeight,
  }) = _RoundResultImpl;

  factory RoundResult.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoundResult(
      score: jsonSerialization['score'] as int,
      comment: jsonSerialization['comment'] as String,
      imagePng: _isc.ByteDataJsonExtension.fromJson(
        jsonSerialization['imagePng'],
      ),
      imageWidth: jsonSerialization['imageWidth'] as int,
      imageHeight: jsonSerialization['imageHeight'] as int,
    );
  }

  /// Team score from 0 to 100.
  int score;

  /// One-line comment about the drawing.
  String comment;

  /// Final artwork rendered by the server (PNG, at most 512x512).
  _idt.ByteData imagePng;

  int imageWidth;

  int imageHeight;

  /// Returns a shallow copy of this [RoundResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoundResult copyWith({
    int? score,
    String? comment,
    _idt.ByteData? imagePng,
    int? imageWidth,
    int? imageHeight,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoundResult',
      'score': score,
      'comment': comment,
      'imagePng': imagePng.toJson(),
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoundResult',
      'score': score,
      'comment': comment,
      'imagePng': imagePng.toJson(),
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RoundResultImpl extends RoundResult {
  _RoundResultImpl({
    required int score,
    required String comment,
    required _idt.ByteData imagePng,
    required int imageWidth,
    required int imageHeight,
  }) : super._(
         score: score,
         comment: comment,
         imagePng: imagePng,
         imageWidth: imageWidth,
         imageHeight: imageHeight,
       );

  /// Returns a shallow copy of this [RoundResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoundResult copyWith({
    int? score,
    String? comment,
    _idt.ByteData? imagePng,
    int? imageWidth,
    int? imageHeight,
  }) {
    return RoundResult(
      score: score ?? this.score,
      comment: comment ?? this.comment,
      imagePng: imagePng ?? this.imagePng.clone(),
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
    );
  }
}
