import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

/// Service d'accès à la galerie via photo_manager
class GalleryService {
  /// Demande la permission d'accès à la galerie via photo_manager
  /// Retourne true si l'accès est accordé (total ou limité)
  Future<bool> requestPermission() async {
    final PermissionState ps =
        await PhotoManager.requestPermissionExtend();
    return ps.isAuth || ps.hasAccess;
  }

  /// Vérifie si la permission est déjà accordée, sans déclencher
  /// la boîte de dialogue système
  Future<bool> hasPermission() async {
    final PermissionState ps = await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(),
    );
    return ps.isAuth || ps.hasAccess;
  }

  /// Récupère le nombre total de photos dans la galerie
  Future<int> getTotalPhotoCount() async {
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: true,
    );
    if (albums.isEmpty) return 0;

    // "Recent" album contient toutes les photos
    final recentAlbum = albums.first;
    return recentAlbum.assetCountAsync;
  }

  /// Récupère toutes les photos en pagination
  /// [onBatch] est appelé pour chaque lot de [batchSize] photos
  Future<void> scanAllPhotos({
    required int batchSize,
    required Future<void> Function(List<AssetEntity> batch) onBatch,
    required bool Function() shouldStop,
  }) async {
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: true,
    );

    if (albums.isEmpty) return;

    // Utilise le premier album (qui contient toutes les photos)
    final allPhotosAlbum = albums.first;
    final total = await allPhotosAlbum.assetCountAsync;

    int page = 0;
    int processed = 0;

    while (processed < total) {
      if (shouldStop()) break;

      final assets = await allPhotosAlbum.getAssetListPaged(
        page: page,
        size: batchSize,
      );

      if (assets.isEmpty) break;

      await onBatch(assets);

      processed += assets.length;
      page++;
    }
  }

  /// Retourne le chemin absolu d'un asset ou null si impossible
  Future<String?> getAssetPath(AssetEntity asset) async {
    final file = await asset.file;
    return file?.path;
  }

  /// Retourne les bytes de la miniature d'un asset
  Future<Uint8List?> getAssetThumbnail(
    AssetEntity asset, {
    int width = 200,
    int height = 200,
  }) async {
    return asset.thumbnailDataWithSize(
      ThumbnailSize(width, height),
      quality: 85,
    );
  }

  /// Ouvre les paramètres de l'app pour la permission
  Future<void> openSettings() async {
    await PhotoManager.openSetting();
  }
}
