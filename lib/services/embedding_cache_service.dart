import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../core/constants/app_constants.dart';

/// Cache persistant des embeddings faciaux (SQLite).
///
/// Chaque photo de la galerie est indexée par son id d'asset et sa date de
/// modification : après le premier scan, les photos inchangées ne sont plus
/// ni re-détectées ni re-encodées, ce qui rend les recherches suivantes
/// quasi instantanées.
///
/// Une entrée avec zéro visage est aussi mémorisée, pour ne pas relancer
/// la détection sur les photos sans visage.
class EmbeddingCacheService {
  static const String _dbName = 'face_embeddings.db';
  static const int _dbVersion = 1;

  Database? _db;

  Future<Database> _database() async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    _db = await openDatabase(
      p.join(dir.path, _dbName),
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE face_embeddings (
            asset_id TEXT PRIMARY KEY,
            modified_ms INTEGER NOT NULL,
            face_count INTEGER NOT NULL,
            embeddings BLOB
          )
        ''');
      },
    );
    return _db!;
  }

  /// Retourne les embeddings mis en cache pour cet asset, ou null si la photo
  /// n'est pas dans le cache ou a été modifiée depuis.
  Future<List<List<double>>?> get(String assetId, int modifiedMs) async {
    final db = await _database();
    final rows = await db.query(
      'face_embeddings',
      where: 'asset_id = ?',
      whereArgs: [assetId],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    if (row['modified_ms'] != modifiedMs) {
      // Photo modifiée depuis la mise en cache → entrée obsolète
      await db.delete(
        'face_embeddings',
        where: 'asset_id = ?',
        whereArgs: [assetId],
      );
      return null;
    }

    final faceCount = row['face_count'] as int;
    if (faceCount == 0) return const [];

    final blob = row['embeddings'] as Uint8List;
    return _decodeEmbeddings(blob, faceCount);
  }

  /// Enregistre les embeddings d'un asset (liste vide = aucun visage).
  Future<void> put(
    String assetId,
    int modifiedMs,
    List<List<double>> embeddings,
  ) async {
    final db = await _database();
    await db.insert(
      'face_embeddings',
      {
        'asset_id': assetId,
        'modified_ms': modifiedMs,
        'face_count': embeddings.length,
        'embeddings': embeddings.isEmpty ? null : _encodeEmbeddings(embeddings),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Nombre d'entrées dans le cache (utile pour le debug / les stats).
  Future<int> count() async {
    final db = await _database();
    final result =
        await db.rawQuery('SELECT COUNT(*) AS c FROM face_embeddings');
    return (result.first['c'] as int?) ?? 0;
  }

  /// Vide entièrement le cache.
  Future<void> clear() async {
    final db = await _database();
    await db.delete('face_embeddings');
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  // ============================================================
  // Sérialisation : embeddings concaténés en un seul blob float32
  // ============================================================

  Uint8List _encodeEmbeddings(List<List<double>> embeddings) {
    final data =
        Float32List(embeddings.length * AppConstants.embeddingSize);
    for (int f = 0; f < embeddings.length; f++) {
      final embedding = embeddings[f];
      for (int i = 0; i < AppConstants.embeddingSize; i++) {
        data[f * AppConstants.embeddingSize + i] = embedding[i];
      }
    }
    return data.buffer.asUint8List();
  }

  List<List<double>> _decodeEmbeddings(Uint8List blob, int faceCount) {
    final data = blob.buffer.asFloat32List(
      blob.offsetInBytes,
      faceCount * AppConstants.embeddingSize,
    );
    return List.generate(
      faceCount,
      (f) => List<double>.from(
        data.sublist(
          f * AppConstants.embeddingSize,
          (f + 1) * AppConstants.embeddingSize,
        ),
      ),
    );
  }
}
