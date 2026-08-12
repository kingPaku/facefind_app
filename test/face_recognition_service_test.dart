import 'package:flutter_test/flutter_test.dart';
import 'package:facefind/core/constants/app_constants.dart';
import 'package:facefind/core/utils/face_match_scoring.dart';

void main() {
  group('face matching scoring', () {
    test('returns full confidence for identical embeddings and zero near threshold', () {
      final nearThreshold = List<double>.filled(AppConstants.embeddingSize, 0.0);
      nearThreshold[0] = AppConstants.recognitionThreshold;

      expect(
        distanceToConfidence(0.0),
        closeTo(100.0, 0.0001),
      );
      expect(
        distanceToConfidence(AppConstants.recognitionThreshold),
        closeTo(0.0, 0.0001),
      );
      expect(
        isMatchByDistance(0.0),
        isTrue,
      );
      expect(
        isMatchByDistance(AppConstants.recognitionThreshold),
        isFalse,
      );
    });
  });
}
