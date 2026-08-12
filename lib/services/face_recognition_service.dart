import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/face_match_scoring.dart';

/// Service de reconnaissance faciale via TFLite (MobileFaceNet)
/// Pipeline : image → crop visage → resize 112x112 → normalisation → embedding 192D
class FaceRecognitionService {
  Interpreter? _interpreter;
  bool _isInitialized = false;

  /// Initialise le modèle TFLite depuis les assets
  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      _interpreter = await Interpreter.fromAsset(AppConstants.modelPath);
      _isInitialized = true;
    } catch (e) {
      throw Exception(
          'Impossible de charger le modèle TFLite: $e\n'
          'Vérifiez que mobilefacenet.tflite est dans assets/models/');
    }
  }

  bool get isInitialized => _isInitialized;

  /// Extrait l'embedding facial depuis le chemin d'une image et un objet Face.
  /// Retourne null si aucun visage n'est trouvé ou si l'extraction échoue.
  Future<List<double>?> getEmbeddingFromPath(
    String imagePath,
    Face face,
  ) async {
    if (!_isInitialized) await initialize();

    try {
      // 1. Charger l'image depuis le disque
      final imageBytes = await File(imagePath).readAsBytes();

      // 2. Décoder l'image
      final decodedImage = img.decodeImage(imageBytes);
      if (decodedImage == null) return null;

      return getEmbeddingFromImage(decodedImage, face);
    } catch (e) {
      return null;
    }
  }

  /// Extrait l'embedding depuis un objet [img.Image] déjà décodé
  Future<List<double>?> getEmbeddingFromImage(
    img.Image decodedImage,
    Face face,
  ) async {
    if (!_isInitialized) await initialize();

    try {
      // 1. Recadrer le visage avec une marge de 20%
      final croppedFace = _cropFace(decodedImage, face);
      if (croppedFace == null) return null;

      // 2. Redimensionner à 112x112 (taille requise par MobileFaceNet)
      final resized = img.copyResize(
        croppedFace,
        width: AppConstants.modelInputSize,
        height: AppConstants.modelInputSize,
        interpolation: img.Interpolation.linear,
      );

      // 3. Préparer le tenseur d'entrée [1, 112, 112, 3]
      final input = _imageToInput(resized);

      // 4. Préparer le tenseur de sortie [1, 192]
      final output = [
        List.filled(AppConstants.embeddingSize, 0.0),
      ];

      // 5. Inférence TFLite
      _interpreter!.run(input, output);

      // 6. Normalisation L2 de l'embedding
      final embedding = List<double>.from(output[0]);
      return _l2Normalize(embedding);
    } catch (e) {
      return null;
    }
  }

  /// Calcule la distance euclidienne entre deux embeddings.
  /// Plus la valeur est petite, plus les visages se ressemblent.
  static double euclideanDistance(List<double> v1, List<double> v2) {
    assert(v1.length == v2.length,
        'Les vecteurs doivent avoir la même dimension');
    double sum = 0.0;
    for (int i = 0; i < v1.length; i++) {
      final diff = v1[i] - v2[i];
      sum += diff * diff;
    }
    return sqrt(sum);
  }

  /// Calcule la similarité cosinus entre deux embeddings (entre 0 et 1).
  static double cosineSimilarity(List<double> v1, List<double> v2) {
    double dot = 0.0, norm1 = 0.0, norm2 = 0.0;
    for (int i = 0; i < v1.length; i++) {
      dot += v1[i] * v2[i];
      norm1 += v1[i] * v1[i];
      norm2 += v2[i] * v2[i];
    }
    if (norm1 == 0 || norm2 == 0) return 0.0;
    return dot / (sqrt(norm1) * sqrt(norm2));
  }

  /// Retourne true si les deux embeddings correspondent à la même personne.
  static bool isMatch(List<double> e1, List<double> e2) {
    return isMatchByDistance(euclideanDistance(e1, e2));
  }

  /// Convertit une distance euclidienne en pourcentage de similarité.
  static double matchConfidence(List<double> e1, List<double> e2) {
    return distanceToConfidence(euclideanDistance(e1, e2));
  }

  // ============================================================
  // Méthodes privées
  // ============================================================

  /// Recadre le visage depuis l'image en ajoutant une marge de 20%
  img.Image? _cropFace(img.Image image, Face face) {
    final bb = face.boundingBox;
    final margin = (bb.width * 0.20).toInt();

    final x = (bb.left - margin).toInt().clamp(0, image.width - 1);
    final y = (bb.top - margin).toInt().clamp(0, image.height - 1);
    final w = (bb.width + margin * 2).toInt().clamp(1, image.width - x);
    final h = (bb.height + margin * 2).toInt().clamp(1, image.height - y);

    if (w <= 0 || h <= 0) return null;
    return img.copyCrop(image, x: x, y: y, width: w, height: h);
  }

  /// Convertit une image 112x112 en tenseur [1, 112, 112, 3] float32
  /// Normalise les pixels de [0,255] vers [-1, 1] (requis par MobileFaceNet)
  List<List<List<List<double>>>> _imageToInput(img.Image image) {
    return List.generate(
      1,
      (_) => List.generate(
        image.height,
        (y) => List.generate(
          image.width,
          (x) {
            final pixel = image.getPixel(x, y);
            return [
              (pixel.r.toDouble() / 127.5) - 1.0,
              (pixel.g.toDouble() / 127.5) - 1.0,
              (pixel.b.toDouble() / 127.5) - 1.0,
            ];
          },
        ),
      ),
    );
  }

  /// Normalisation L2 du vecteur d'embedding
  List<double> _l2Normalize(List<double> vector) {
    double norm = 0.0;
    for (final v in vector) {
      norm += v * v;
    }
    norm = sqrt(norm);
    if (norm == 0) return vector;
    return vector.map((v) => v / norm).toList();
  }

  /// Libère les ressources de l'interpréteur TFLite
  void dispose() {
    _interpreter?.close();
    _isInitialized = false;
  }
}
