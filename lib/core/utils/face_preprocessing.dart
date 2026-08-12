import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Description transférable entre isolates d'un visage à extraire d'une image.
/// Ne contient que des types simples pour pouvoir traverser un [SendPort].
class FaceCropSpec {
  final double left;
  final double top;
  final double width;
  final double height;

  const FaceCropSpec({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });
}

/// Requête de prétraitement : une image encodée + les visages à préparer.
class FacePreprocessRequest {
  final Uint8List imageBytes;
  final List<FaceCropSpec> faces;
  final int inputSize;

  const FacePreprocessRequest({
    required this.imageBytes,
    required this.faces,
    required this.inputSize,
  });
}

/// Décode l'image une seule fois puis prépare chaque visage :
/// crop avec marge → resize [inputSize]×[inputSize] → normalisation [-1, 1].
///
/// Fonction top-level pure, conçue pour être exécutée via [Isolate.run]
/// afin de ne jamais bloquer le thread UI.
/// Retourne un tenseur aplati (Float32List) par visage, ou null si l'un
/// des visages n'a pas pu être extrait.
List<Float32List?> preprocessFaces(FacePreprocessRequest request) {
  final decoded = img.decodeImage(request.imageBytes);
  if (decoded == null) {
    return List<Float32List?>.filled(request.faces.length, null);
  }

  return request.faces
      .map((spec) => _prepareFace(decoded, spec, request.inputSize))
      .toList();
}

Float32List? _prepareFace(img.Image image, FaceCropSpec spec, int inputSize) {
  final cropped = _cropFace(image, spec);
  if (cropped == null) return null;

  final resized = img.copyResize(
    cropped,
    width: inputSize,
    height: inputSize,
    interpolation: img.Interpolation.linear,
  );

  return _toNormalizedFloat32(resized);
}

/// Recadre le visage en ajoutant une marge de 20 % autour de la bounding box.
img.Image? _cropFace(img.Image image, FaceCropSpec spec) {
  final margin = (spec.width * 0.20).toInt();

  final x = (spec.left - margin).toInt().clamp(0, image.width - 1);
  final y = (spec.top - margin).toInt().clamp(0, image.height - 1);
  final w = (spec.width + margin * 2).toInt().clamp(1, image.width - x);
  final h = (spec.height + margin * 2).toInt().clamp(1, image.height - y);

  if (w <= 0 || h <= 0) return null;
  return img.copyCrop(image, x: x, y: y, width: w, height: h);
}

/// Convertit l'image en tenseur aplati float32 normalisé de [0,255] vers [-1,1]
/// (format d'entrée attendu par MobileFaceNet).
Float32List _toNormalizedFloat32(img.Image image) {
  final data = Float32List(image.width * image.height * 3);
  int i = 0;
  for (int y = 0; y < image.height; y++) {
    for (int x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      data[i++] = (pixel.r.toDouble() / 127.5) - 1.0;
      data[i++] = (pixel.g.toDouble() / 127.5) - 1.0;
      data[i++] = (pixel.b.toDouble() / 127.5) - 1.0;
    }
  }
  return data;
}
