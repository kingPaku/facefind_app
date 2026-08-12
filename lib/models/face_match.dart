import 'dart:typed_data';

/// Représente un résultat de correspondance trouvé dans la galerie
class FaceMatch {
  final String assetId;
  final String? filePath;
  final Uint8List? thumbnail;
  final double confidence; // 0.0 à 100.0
  final double distance;   // Distance euclidienne brute (plus petite = meilleur match)
  final DateTime? dateCreated;

  const FaceMatch({
    required this.assetId,
    this.filePath,
    this.thumbnail,
    required this.confidence,
    required this.distance,
    this.dateCreated,
  });

  /// Niveau de qualité du match
  MatchQuality get quality {
    if (confidence >= 80) return MatchQuality.high;
    if (confidence >= 50) return MatchQuality.medium;
    return MatchQuality.low;
  }

  @override
  String toString() =>
      'FaceMatch(assetId: $assetId, confidence: ${confidence.toStringAsFixed(1)}%)';
}

enum MatchQuality { high, medium, low }

/// État de la recherche en cours
class SearchState {
  final int totalPhotos;
  final int processedPhotos;
  final bool isRunning;
  final bool isComplete;
  final String? errorMessage;
  final List<FaceMatch> matches;

  const SearchState({
    this.totalPhotos = 0,
    this.processedPhotos = 0,
    this.isRunning = false,
    this.isComplete = false,
    this.errorMessage,
    this.matches = const [],
  });

  double get progress =>
      totalPhotos == 0 ? 0.0 : processedPhotos / totalPhotos;

  SearchState copyWith({
    int? totalPhotos,
    int? processedPhotos,
    bool? isRunning,
    bool? isComplete,
    String? errorMessage,
    List<FaceMatch>? matches,
  }) {
    return SearchState(
      totalPhotos: totalPhotos ?? this.totalPhotos,
      processedPhotos: processedPhotos ?? this.processedPhotos,
      isRunning: isRunning ?? this.isRunning,
      isComplete: isComplete ?? this.isComplete,
      errorMessage: errorMessage ?? this.errorMessage,
      matches: matches ?? this.matches,
    );
  }
}
