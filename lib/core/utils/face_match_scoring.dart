import '../constants/app_constants.dart';

/// Convertit une distance euclidienne en score de confiance en pourcentage.
/// Une distance nulle donne 100 % ; la distance égale au seuil donne 0 %.
double distanceToConfidence(
  double distance, {
  double threshold = AppConstants.recognitionThreshold,
}) {
  if (threshold <= 0) return 0.0;

  final normalized = (1.0 - (distance / threshold)).clamp(0.0, 1.0);
  return normalized * 100.0;
}

/// Indique si une distance correspond à un match selon le seuil défini.
bool isMatchByDistance(
  double distance, {
  double threshold = AppConstants.recognitionThreshold,
}) {
  return distance < threshold;
}
