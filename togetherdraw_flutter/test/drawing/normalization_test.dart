import 'package:flutter_test/flutter_test.dart';
import 'package:togetherdraw/drawing/drawing_models.dart';

void main() {
  group('NormalizedPoint.fromLocal', () {
    test('maps local pixels on a square canvas to 0..1 coordinates', () {
      expect(
        NormalizedPoint.fromLocal(const Offset(50, 100), 200),
        const NormalizedPoint(0.25, 0.5),
      );
      expect(
        NormalizedPoint.fromLocal(const Offset(0, 0), 200),
        const NormalizedPoint(0, 0),
      );
      expect(
        NormalizedPoint.fromLocal(const Offset(200, 200), 200),
        const NormalizedPoint(1, 1),
      );
    });

    test(
      'the same relative position normalizes identically on every canvas size',
      () {
        // A point at the same fraction of the canvas on a small phone, a large
        // phone and a tablet must produce identical normalized coordinates.
        const fraction = Offset(0.3, 0.65);
        for (final side in [180.0, 320.0, 430.0, 1024.0]) {
          final point = NormalizedPoint.fromLocal(
            Offset(fraction.dx * side, fraction.dy * side),
            side,
          );
          expect(point.x, closeTo(0.3, 1e-12));
          expect(point.y, closeTo(0.65, 1e-12));
        }
      },
    );

    test('round-trips through toLocal at any size', () {
      const point = NormalizedPoint(0.25, 0.75);
      for (final side in [100.0, 360.0, 512.0]) {
        final local = point.toLocal(side);
        expect(local, Offset(0.25 * side, 0.75 * side));
        final roundTripped = NormalizedPoint.fromLocal(local, side);
        expect(roundTripped.x, closeTo(point.x, 1e-12));
        expect(roundTripped.y, closeTo(point.y, 1e-12));
      }
    });

    test('clamps positions outside the canvas to the edges', () {
      expect(
        NormalizedPoint.fromLocal(const Offset(-40, -10), 200),
        const NormalizedPoint(0, 0),
      );
      expect(
        NormalizedPoint.fromLocal(const Offset(260, 500), 200),
        const NormalizedPoint(1, 1),
      );
      final outside = NormalizedPoint.fromLocal(const Offset(-5, 230), 200);
      expect(outside.x, 0);
      expect(outside.y, 1);
    });

    test('returns the origin when the canvas has no size yet', () {
      expect(
        NormalizedPoint.fromLocal(const Offset(10, 20), 0),
        const NormalizedPoint(0, 0),
      );
      expect(
        NormalizedPoint.fromLocal(const Offset(10, 20), -5),
        const NormalizedPoint(0, 0),
      );
    });

    test('equality and hashCode are value based', () {
      const a = NormalizedPoint(0.1, 0.2);
      const b = NormalizedPoint(0.1, 0.2);
      const c = NormalizedPoint(0.2, 0.1);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
