import 'dart:math';
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Description transférable entre isolates d'un visage à extraire d'une image.
/// Ne contient que des types simples pour pouvoir traverser un [SendPort].
class FaceCropSpec {
  final double left;
  final double top;
  final double width;
  final double height;

  /// Position des yeux (landmarks ML Kit), utilisée pour aligner le visage.
  final double? leftEyeX;
  final double? leftEyeY;
  final double? rightEyeX;
  final double? rightEyeY;

  const FaceCropSpec({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.leftEyeX,
    this.leftEyeY,
    this.rightEyeX,
    this.rightEyeY,
  });

  bool get hasEyes =>
      leftEyeX != null &&
      leftEyeY != null &&
      rightEyeX != null &&
      rightEyeY != null;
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
/// alignement par les yeux → crop avec marge → resize [inputSize]×[inputSize]
/// → normalisation [-1, 1].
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

  // Applique l'orientation EXIF : ML Kit (InputImage.fromFilePath) en tient
  // compte pour ses bounding boxes, les pixels doivent donc être orientés
  // de la même façon avant le crop.
  final oriented = img.bakeOrientation(decoded);

  return request.faces
      .map((spec) => _prepareFace(oriented, spec, request.inputSize))
      .toList();
}

Float32List? _prepareFace(img.Image image, FaceCropSpec spec, int inputSize) {
  img.Image? faceChip;
  if (spec.hasEyes) {
    faceChip = _alignAndCrop(image, spec);
  }
  // Sans landmarks (ou rotation négligeable) : simple crop avec marge
  faceChip ??= _cropFace(image, spec);
  if (faceChip == null) return null;

  final resized = img.copyResize(
    faceChip,
    width: inputSize,
    height: inputSize,
    interpolation: img.Interpolation.linear,
  );

  return _toNormalizedFloat32(resized);
}

/// Angle de la ligne des yeux par rapport à l'horizontale, en degrés,
/// ramené dans [-90°, 90°] pour être indépendant de l'ordre œil gauche/droit.
double eyeLineAngleDegrees(FaceCropSpec spec) {
  var angle = atan2(
    spec.rightEyeY! - spec.leftEyeY!,
    spec.rightEyeX! - spec.leftEyeX!,
  );
  if (angle > pi / 2) angle -= pi;
  if (angle < -pi / 2) angle += pi;
  return angle * 180.0 / pi;
}

/// Aligne le visage (yeux à l'horizontale) puis le recadre.
/// Retourne null si la rotation est négligeable ou le crop impossible,
/// auquel cas l'appelant retombe sur le crop simple.
img.Image? _alignAndCrop(img.Image image, FaceCropSpec spec) {
  final angleDeg = eyeLineAngleDegrees(spec);

  // En dessous de 3°, la rotation n'apporte rien : crop simple
  if (angleDeg.abs() < 3.0) return null;

  final centerX = spec.left + spec.width / 2;
  final centerY = spec.top + spec.height / 2;

  // 1. Crop grossier centré sur le visage, avec 40 % de marge pour
  //    que la rotation ne fasse pas entrer de coins vides dans le chip final
  final coarseSide = (max(spec.width, spec.height) * 1.4).round();
  final coarse = _cropCentered(image, centerX, centerY, coarseSide);
  if (coarse == null) return null;

  // 2. Rotation inverse pour ramener la ligne des yeux à l'horizontale
  final rotated = img.copyRotate(
    coarse,
    angle: -angleDeg,
    interpolation: img.Interpolation.linear,
  );

  // 3. Crop final centré : taille du visage + 20 % de marge
  final targetSide = (max(spec.width, spec.height) * 1.2).round();
  return _cropCentered(
    rotated,
    rotated.width / 2,
    rotated.height / 2,
    targetSide,
  );
}

/// Recadre un carré de [side] pixels centré sur (cx, cy), borné à l'image.
img.Image? _cropCentered(img.Image image, double cx, double cy, int side) {
  final half = side / 2;
  final x = (cx - half).round().clamp(0, image.width - 1);
  final y = (cy - half).round().clamp(0, image.height - 1);
  final w = side.clamp(1, image.width - x);
  final h = side.clamp(1, image.height - y);

  if (w < 8 || h < 8) return null;
  return img.copyCrop(image, x: x, y: y, width: w, height: h);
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
