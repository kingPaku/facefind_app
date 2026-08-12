import 'package:flutter_test/flutter_test.dart';
import 'package:facefind/core/utils/face_preprocessing.dart';

FaceCropSpec _specWithEyes({
  required double lx,
  required double ly,
  required double rx,
  required double ry,
}) {
  return FaceCropSpec(
    left: 0,
    top: 0,
    width: 100,
    height: 100,
    leftEyeX: lx,
    leftEyeY: ly,
    rightEyeX: rx,
    rightEyeY: ry,
  );
}

void main() {
  group('eyeLineAngleDegrees', () {
    test('des yeux horizontaux donnent un angle nul', () {
      final spec = _specWithEyes(lx: 30, ly: 40, rx: 70, ry: 40);
      expect(eyeLineAngleDegrees(spec), closeTo(0.0, 0.0001));
    });

    test('une inclinaison de 45° est mesurée correctement', () {
      final spec = _specWithEyes(lx: 30, ly: 40, rx: 70, ry: 80);
      expect(eyeLineAngleDegrees(spec), closeTo(45.0, 0.0001));
    });

    test('l\'angle est indépendant de l\'ordre œil gauche/droit', () {
      final normal = _specWithEyes(lx: 30, ly: 40, rx: 70, ry: 60);
      final swapped = _specWithEyes(lx: 70, ly: 60, rx: 30, ry: 40);
      expect(
        eyeLineAngleDegrees(normal),
        closeTo(eyeLineAngleDegrees(swapped), 0.0001),
      );
    });

    test('l\'angle reste dans [-90°, 90°]', () {
      final spec = _specWithEyes(lx: 70, ly: 80, rx: 30, ry: 40);
      final angle = eyeLineAngleDegrees(spec);
      expect(angle, greaterThanOrEqualTo(-90.0));
      expect(angle, lessThanOrEqualTo(90.0));
    });
  });

  group('FaceCropSpec.hasEyes', () {
    test('vrai uniquement si les deux yeux sont présents', () {
      expect(
        _specWithEyes(lx: 1, ly: 2, rx: 3, ry: 4).hasEyes,
        isTrue,
      );
      expect(
        const FaceCropSpec(left: 0, top: 0, width: 10, height: 10).hasEyes,
        isFalse,
      );
      expect(
        const FaceCropSpec(
          left: 0,
          top: 0,
          width: 10,
          height: 10,
          leftEyeX: 1,
          leftEyeY: 2,
        ).hasEyes,
        isFalse,
      );
    });
  });
}
