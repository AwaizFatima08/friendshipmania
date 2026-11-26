import 'package:flutter/material.dart';

/// The visible-artwork rectangle inside a 1024x1024 cutout, as fractions.
class ArtCrop {
  final double left;
  final double top;
  final double width;
  final double height;

  const ArtCrop(this.left, this.top, this.width, this.height);

  static const full = ArtCrop(0, 0, 1, 1);
}

/// Measured with `convert <file> -trim -format '%w x %h at %O'` and padded
/// ~1% each side. The homidev cutouts keep wide transparent margins (and the
/// art isn't always centred), so showing the whole canvas made them tiny.
/// When swapping in new art, re-measure and add it here.
const Map<String, ArtCrop> artCrops = {
  // Mascot (detective bean, 3D glossy, Nov 2026)
  'assets/images/20261126-1444-friendshipmania-icon-01_cutout.png':
      ArtCrop(0.166, 0.145, 0.669, 0.775),
  // Sleepy mascot (empty "My verdicts")
  'assets/images/20261126-1456-friendshipmania-icon-01_cutout.png':
      ArtCrop(0.146, 0.231, 0.686, 0.712),
  // Verdict stickers
  'assets/images/20261126-1452-friendshipmania-icon-01_cutout.png':
      ArtCrop(0.197, 0.189, 0.586, 0.729),
  'assets/images/20261010-1125-friendshipmania-icon-03_cutout.png':
      ArtCrop(0.233, 0.243, 0.531, 0.506),
  'assets/images/20261126-1449-friendshipmania-icon-01_cutout.png':
      ArtCrop(0.206, 0.112, 0.591, 0.801),
  'assets/images/20261126-1454-friendshipmania-icon-01_cutout.png':
      ArtCrop(0.108, 0.200, 0.802, 0.634),
  'assets/images/20261010-1127-friendshipmania-icon-02_cutout.png':
      ArtCrop(0.175, 0.116, 0.652, 0.330),
};

/// Shows only the artwork part of an approved cutout, scaled to [height].
/// The source file is used as-is (no re-cropped copies to keep in sync).
class CroppedArt extends StatelessWidget {
  const CroppedArt({
    super.key,
    required this.asset,
    required this.height,
    this.semanticLabel,
    this.fallback,
  });

  final String asset;
  final double height;
  final String? semanticLabel;

  /// Shown if the image can't be decoded.
  final Widget? fallback;

  /// Alignment that places the crop's top-left at the parent's top-left
  /// when `Align` shows only `factor` of the child.
  static double _align(double start, double factor) =>
      factor >= 1 ? 0 : 2 * start / (1 - factor) - 1;

  @override
  Widget build(BuildContext context) {
    final crop = artCrops[asset] ?? ArtCrop.full;
    return SizedBox(
      height: height,
      width: height * crop.width / crop.height,
      child: FittedBox(
        fit: BoxFit.contain,
        child: ClipRect(
          child: Align(
            alignment: Alignment(
              _align(crop.left, crop.width),
              _align(crop.top, crop.height),
            ),
            widthFactor: crop.width,
            heightFactor: crop.height,
            child: Image.asset(
              asset,
              width: 1024,
              height: 1024,
              // Decode smaller to save memory, but stretch back to the full
              // 1024 box: without `fit`, a 640 px decode would be drawn at its
              // natural size in the middle and everything would shrink.
              cacheWidth: 640,
              fit: BoxFit.fill,
              semanticLabel: semanticLabel,
              errorBuilder: (_, _, _) =>
                  fallback ?? const SizedBox(width: 1024, height: 1024),
            ),
          ),
        ),
      ),
    );
  }
}
