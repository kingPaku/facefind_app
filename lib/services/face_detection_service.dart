import 'dart:typed_data';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Service de détection de visages via Google ML Kit
class FaceDetectionService {
  late final FaceDetector _detector;

  FaceDetectionService() {
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        // Active les landmarks pour une détection plus robuste
        enableLandmarks: true,
        // Active la classification (yeux ouverts/fermés, sourire)
        enableClassification: false,
        // Taille minimale du visage relative à l'image (5% minimum)
        minFaceSize: 0.05,
        // Mode de détection précis (plus lent mais plus fiable)
        performanceMode: FaceDetectorMode.accurate,
      ),
    );
  }

  /// Détecte les visages dans un fichier image et retourne les faces trouvées
  Future<List<Face>> detectFacesFromPath(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    try {
      return await _detector.processImage(inputImage);
    } catch (e) {
      return [];
    }
  }

  /// Détecte les visages dans une image en mémoire (bytes)
  Future<List<Face>> detectFacesFromBytes({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  }) async {
    final inputImage = InputImage.fromBytes(bytes: bytes, metadata: metadata);
    try {
      return await _detector.processImage(inputImage);
    } catch (e) {
      return [];
    }
  }

  /// Retourne true si l'image contient au moins un visage
  Future<bool> hasFace(String imagePath) async {
    final faces = await detectFacesFromPath(imagePath);
    return faces.isNotEmpty;
  }

  /// Libère les ressources du détecteur
  Future<void> dispose() async {
    await _detector.close();
  }
}
