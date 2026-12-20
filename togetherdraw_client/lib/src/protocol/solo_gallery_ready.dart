/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

part of 'room_event.dart';

/// All solo drawings were scored (or marked no submission), sorted lowest
/// score first for the staggered gallery reveal.
abstract class SoloGalleryReady extends _il2as5qe.RoomEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SoloGalleryReady._({
    required super.seq,
    required this.entries,
  });

  factory SoloGalleryReady({
    required int seq,
    required List<_ifi3w8te.SoloGalleryEntry> entries,
  }) = _SoloGalleryReadyImpl;

  factory SoloGalleryReady.fromJson(Map<String, dynamic> jsonSerialization) {
    return SoloGalleryReady(
      seq: jsonSerialization['seq'] as int,
      entries: _ig07gvvq.Protocol()
          .deserialize<List<_ifi3w8te.SoloGalleryEntry>>(
            jsonSerialization['entries'],
          ),
    );
  }

  List<_ifi3w8te.SoloGalleryEntry> entries;

  /// Returns a shallow copy of this [SoloGalleryReady]
  /// with some or all fields replaced by the given arguments.
  @override
  @_isc.useResult
  SoloGalleryReady copyWith({
    int? seq,
    List<_ifi3w8te.SoloGalleryEntry>? entries,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SoloGalleryReady',
      'seq': seq,
      'entries': entries.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SoloGalleryReady',
      'seq': seq,
      'entries': entries.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SoloGalleryReadyImpl extends SoloGalleryReady {
  _SoloGalleryReadyImpl({
    required int seq,
    required List<_ifi3w8te.SoloGalleryEntry> entries,
  }) : super._(
         seq: seq,
         entries: entries,
       );

  /// Returns a shallow copy of this [SoloGalleryReady]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SoloGalleryReady copyWith({
    int? seq,
    List<_ifi3w8te.SoloGalleryEntry>? entries,
  }) {
    return SoloGalleryReady(
      seq: seq ?? this.seq,
      entries: entries ?? this.entries.map((e0) => e0.copyWith()).toList(),
    );
  }
}
