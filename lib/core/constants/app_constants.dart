/// Constantes globales de l'application FaceFind
class AppConstants {
  // === Modèle TFLite ===
  static const String modelPath = 'assets/models/mobilefacenet.tflite';
  static const int modelInputSize = 112; // 112x112 pixels
  static const int embeddingSize = 192;  // Taille du vecteur d'embedding

  // === Seuil de reconnaissance ===
  // Distance euclidienne < seuil => même personne
  static const double recognitionThreshold = 1.0;
  // Seuil strict pour haute confiance
  static const double highConfidenceThreshold = 0.6;

  // === Galerie ===
  // Nombre de photos traitées par lot (économise la RAM)
  static const int galleryBatchSize = 10;

  // === UI ===
  static const String appName = 'FaceFind';
  static const String appVersion = '1.0.0';

  // === SharedPreferences Keys ===
  static const String keyLastSearchDate = 'last_search_date';
  static const String keySearchHistory = 'search_history';

  // === Score de confiance affiché ===
  /// Convertit la distance euclidienne en pourcentage de similarité (0-100%)
  static double distanceToConfidence(double distance) {
    // Normalisation : distance=0 → 100%, distance=threshold → 0%
    final score = (1.0 - (distance / recognitionThreshold)).clamp(0.0, 1.0);
    return score * 100;
  }
}
