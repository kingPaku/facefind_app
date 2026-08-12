import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/face_match_scoring.dart';
import '../core/utils/face_preprocessing.dart';

/// Service de reconnaissance faciale via TFLite (MobileFaceNet)
/// Pipeline : image → crop visage → resize 112x112 → normalisation → embedding 192D
///
/// Tout le travail lourd est hors du thread UI :
/// - le décodage/prétraitement des images tourne dans un isolate ([Isolate.run])
/// - l'inférence TFLite passe par un [IsolateInterpreter]
class FaceRecognitionService {
  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  bool _isInitialized = false;

  /// Initialise le modèle TFLite depuis les assets
  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      _interpreter = await Interpreter.fromAsset(AppConstants.modelPath);
      _isolateInterpreter =
          await IsolateInterpreter.create(address: _interpreter!.address);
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
    try {
      final imageBytes = await File(imagePath).readAsBytes();
      final embeddings = await getEmbeddingsFromBytes(imageBytes, [face]);
      return embeddings.isEmpty ? null : embeddings.first;
    } catch (e) {
      return null;
    }
  }

  /// Extrait les embeddings de tous les [faces] présents dans une image.
  /// L'image n'est décodée qu'une seule fois, dans un isolate dédié.
  /// Les visages dont l'extraction échoue sont ignorés.
  Future<List<List<double>>> getEmbeddingsFromBytes(
    Uint8List imageBytes,
    List<Face> faces,
  ) async {
    if (!_isInitialized) await initialize();
    if (faces.isEmpty) return const [];

    final request = FacePreprocessRequest(
      imageBytes: imageBytes,
      faces: faces.map(_toCropSpec).toList(),
      inputSize: AppConstants.modelInputSize,
    );

    // Décodage + crop + resize + normalisation hors du thread UI
    final inputs = await Isolate.run(() => preprocessFaces(request));

    final embeddings = <List<double>>[];
    for (final input in inputs) {
      if (input == null) continue;
      final embedding = await _runInference(input);
      if (embedding != null) embeddings.add(embedding);
    }
    return embeddings;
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

  FaceCropSpec _toCropSpec(Face face) {
    final bb = face.boundingBox;
    final leftEye = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final rightEye = face.landmarks[FaceLandmarkType.rightEye]?.position;
    return FaceCropSpec(
      left: bb.left,
      top: bb.top,
      width: bb.width,
      height: bb.height,
      leftEyeX: leftEye?.x.toDouble(),
      leftEyeY: leftEye?.y.toDouble(),
      rightEyeX: rightEye?.x.toDouble(),
      rightEyeY: rightEye?.y.toDouble(),
    );
  }

  /// Lance l'inférence TFLite (dans l'isolate de l'interpréteur)
  /// et retourne l'embedding normalisé L2.
  Future<List<double>?> _runInference(Float32List input) async {
    try {
      final output = [List.filled(AppConstants.embeddingSize, 0.0)];
      await _isolateInterpreter!.run(
        input.reshape([
          1,
          AppConstants.modelInputSize,
          AppConstants.modelInputSize,
          3,
        ]),
        output,
      );
      return _l2Normalize(List<double>.from(output[0]));
    } catch (e) {
      return null;
    }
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
    _isolateInterpreter?.close();
    _interpreter?.close();
    _isolateInterpreter = null;
    _interpreter = null;
    _isInitialized = false;
  }
}
