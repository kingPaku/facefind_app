import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/face_match_scoring.dart';
import '../../models/face_match.dart';
import '../../services/embedding_cache_service.dart';
import '../../services/face_detection_service.dart';
import '../../services/face_recognition_service.dart';
import '../../services/gallery_service.dart';

/// Provider de gestion de la recherche de visages
/// Orchestre la détection → reconnaissance → scan galerie
class SearchProvider extends ChangeNotifier {
  final FaceDetectionService _detectionService = FaceDetectionService();
  final FaceRecognitionService _recognitionService = FaceRecognitionService();
  final GalleryService _galleryService = GalleryService();
  final EmbeddingCacheService _cacheService = EmbeddingCacheService();
  final ImagePicker _imagePicker = ImagePicker();

  // === État de la photo de référence ===
  String? _referencePath;
  Uint8List? _referenceBytes;
  List<double>? _referenceEmbedding;
  bool _referenceHasFace = false;
  String? _referenceError;

  // === État de la recherche ===
  SearchState _searchState = const SearchState();
  bool _shouldStop = false;

  // === Getters ===
  String? get referencePath => _referencePath;
  Uint8List? get referenceBytes => _referenceBytes;
  List<double>? get referenceEmbedding => _referenceEmbedding;
  bool get referenceHasFace => _referenceHasFace;
  String? get referenceError => _referenceError;
  SearchState get searchState => _searchState;
  bool get isSearching => _searchState.isRunning;
  bool get hasResults => _searchState.matches.isNotEmpty;
  bool get isModelReady => _recognitionService.isInitialized;

  // ============================================================
  // Initialisation
  // ============================================================

  Future<void> initializeModel() async {
    try {
      await _recognitionService.initialize();
      notifyListeners();
    } catch (e) {
      debugPrint('Erreur initialisation modèle: $e');
    }
  }

  // ============================================================
  // Sélection de la photo de référence
  // ============================================================

  /// Ouvre le sélecteur de photo et charge la photo de référence
  Future<void> pickReferencePhoto() async {
    try {
      _referenceError = null;
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      if (picked == null) return;

      await _loadReferenceFromPath(picked.path);
    } catch (e) {
      _referenceError = 'Erreur lors du chargement de la photo: $e';
      notifyListeners();
    }
  }

  /// Prend une photo depuis la caméra comme référence
  Future<void> captureReferencePhoto() async {
    try {
      _referenceError = null;
      final XFile? captured = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
        preferredCameraDevice: CameraDevice.front,
      );

      if (captured == null) return;

      await _loadReferenceFromPath(captured.path);
    } catch (e) {
      _referenceError = 'Erreur lors de la capture: $e';
      notifyListeners();
    }
  }

  Future<void> _loadReferenceFromPath(String path) async {
    _referencePath = path;
    _referenceBytes = null;
    _referenceEmbedding = null;
    _referenceHasFace = false;
    _referenceError = null;
    notifyListeners();

    // 1. Détecter les visages dans la photo de référence
    final faces = await _detectionService.detectFacesFromPath(path);

    if (faces.isEmpty) {
      _referenceHasFace = false;
      _referenceError =
          'Aucun visage détecté dans cette photo. '
          'Veuillez choisir une photo avec un visage clairement visible.';
      notifyListeners();
      return;
    }

    _referenceHasFace = true;

    // 2. Utiliser le visage le plus grand (le plus proche)
    final mainFace = faces.reduce((a, b) =>
        a.boundingBox.width > b.boundingBox.width ? a : b);

    // 3. Générer l'embedding
    if (!_recognitionService.isInitialized) {
      await _recognitionService.initialize();
    }

    _referenceEmbedding =
        await _recognitionService.getEmbeddingFromPath(path, mainFace);

    if (_referenceEmbedding == null) {
      _referenceError =
          'Impossible d\'extraire les caractéristiques du visage. '
          'Essayez une photo avec un visage plus grand et mieux éclairé.';
    }

    notifyListeners();
  }

  // ============================================================
  // Lancement de la recherche dans la galerie
  // ============================================================

  Future<void> startSearch() async {
    if (_referenceEmbedding == null) return;
    if (_searchState.isRunning) return;

    _shouldStop = false;
    _searchState = const SearchState(isRunning: true);
    notifyListeners();

    try {
      // 1. Compter les photos totales
      final totalCount = await _galleryService.getTotalPhotoCount();

      _searchState = _searchState.copyWith(totalPhotos: totalCount);
      notifyListeners();

      int processed = 0;
      final List<FaceMatch> matches = [];

      // 2. Scanner la galerie par lots
      await _galleryService.scanAllPhotos(
        batchSize: AppConstants.galleryBatchSize,
        shouldStop: () => _shouldStop,
        onBatch: (batch) async {
          for (final asset in batch) {
            if (_shouldStop) return;

            final match = await _processAsset(asset);
            if (match != null) {
              matches.add(match);
              // Trier par confiance décroissante
              matches.sort((a, b) => b.confidence.compareTo(a.confidence));
            }

            processed++;
            _searchState = _searchState.copyWith(
              processedPhotos: processed,
              matches: List.from(matches),
            );
            notifyListeners();
          }
        },
      );

      _searchState = _searchState.copyWith(
        isRunning: false,
        isComplete: true,
        matches: matches,
      );
    } catch (e) {
      _searchState = _searchState.copyWith(
        isRunning: false,
        errorMessage: 'Erreur lors de la recherche: $e',
      );
    }

    notifyListeners();
  }

  /// Arrête la recherche en cours
  void stopSearch() {
    _shouldStop = true;
    _searchState = _searchState.copyWith(
      isRunning: false,
      isComplete: true,
    );
    notifyListeners();
  }

  /// Remet l'état à zéro pour une nouvelle recherche
  void reset() {
    _shouldStop = false;
    _referencePath = null;
    _referenceBytes = null;
    _referenceEmbedding = null;
    _referenceHasFace = false;
    _referenceError = null;
    _searchState = const SearchState();
    notifyListeners();
  }

  // ============================================================
  // Traitement d'un asset de galerie
  // ============================================================

  Future<FaceMatch?> _processAsset(AssetEntity asset) async {
    try {
      final modifiedMs = asset.modifiedDateTime.millisecondsSinceEpoch;

      // 1. Consulter le cache : si la photo a déjà été analysée et n'a pas
      //    changé, on réutilise ses embeddings sans aucun travail ML.
      String? path;
      var embeddings = await _cacheService.get(asset.id, modifiedMs);

      if (embeddings == null) {
        // 2. Cache manquant → détection + extraction, puis mise en cache
        path = await _galleryService.getAssetPath(asset);
        if (path == null) return null;

        final faces = await _detectionService.detectFacesFromPath(path);
        if (faces.isEmpty) {
          await _cacheService.put(asset.id, modifiedMs, const []);
          return null;
        }

        // Décodage unique de l'image, hors thread UI
        final imageBytes = await File(path).readAsBytes();
        embeddings = await _recognitionService.getEmbeddingsFromBytes(
          imageBytes,
          faces,
        );
        await _cacheService.put(asset.id, modifiedMs, embeddings);
      }

      // 3. Comparer chaque embedding avec la référence
      final bestDistance = _bestDistance(embeddings);
      if (bestDistance == null) return null;

      // Le chemin n'est résolu que pour les photos qui matchent
      path ??= await _galleryService.getAssetPath(asset);
      final thumbnail = await _galleryService.getAssetThumbnail(asset);

      return FaceMatch(
        assetId: asset.id,
        filePath: path,
        thumbnail: thumbnail,
        confidence: distanceToConfidence(bestDistance),
        distance: bestDistance,
        dateCreated: asset.createDateTime,
      );
    } catch (e) {
      // Photo corrompue ou inaccessible → on passe
      debugPrint('Erreur traitement asset ${asset.id}: $e');
    }

    return null;
  }

  /// Retourne la plus petite distance sous le seuil, ou null si aucun match.
  double? _bestDistance(List<List<double>> embeddings) {
    double? best;
    for (final embedding in embeddings) {
      final distance = FaceRecognitionService.euclideanDistance(
        _referenceEmbedding!,
        embedding,
      );
      if (!isMatchByDistance(distance)) continue;
      if (best == null || distance < best) {
        best = distance;
      }
    }
    return best;
  }

  @override
  void dispose() {
    _detectionService.dispose();
    _recognitionService.dispose();
    _cacheService.close();
    super.dispose();
  }
}
