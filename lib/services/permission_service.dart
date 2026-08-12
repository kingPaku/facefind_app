import 'package:permission_handler/permission_handler.dart';

/// Gère les permissions d'accès à la galerie
class PermissionService {
  /// Demande l'accès à la galerie photo
  /// Retourne true si la permission est accordée
  Future<bool> requestGalleryPermission() async {
    // Android 13+ utilise READ_MEDIA_IMAGES
    // Android 12 et inférieur utilise READ_EXTERNAL_STORAGE
    final status = await Permission.photos.request();

    if (status.isGranted) {
      return true;
    }

    // Fallback pour les anciens Android
    if (status.isDenied) {
      final storageStatus = await Permission.storage.request();
      return storageStatus.isGranted;
    }

    return false;
  }

  /// Vérifie si la permission est déjà accordée (sans demander)
  Future<bool> hasGalleryPermission() async {
    final photos = await Permission.photos.status;
    if (photos.isGranted) return true;

    final storage = await Permission.storage.status;
    return storage.isGranted;
  }

  /// Ouvre les paramètres de l'application pour permettre à l'utilisateur
  /// d'accorder manuellement la permission
  Future<void> openSettings() async {
    await openAppSettings();
  }

  /// Retourne un message d'erreur lisible selon le statut de permission
  String getPermissionMessage(PermissionStatus status) {
    switch (status) {
      case PermissionStatus.denied:
        return 'L\'accès à la galerie a été refusé. '
            'Veuillez autoriser l\'accès dans les paramètres.';
      case PermissionStatus.permanentlyDenied:
        return 'Permission refusée définitivement. '
            'Ouvrez les paramètres pour l\'activer manuellement.';
      case PermissionStatus.restricted:
        return 'L\'accès à la galerie est restreint sur cet appareil.';
      default:
        return 'Permission non accordée.';
    }
  }
}
