import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Raw RGBA pixels of one rendered frame.
class SampledFrame {
  SampledFrame({required this.pixels, required this.width, required this.height, this.image});

  final Uint8List pixels;
  final int width;
  final int height;

  /// Kept only when requested. The owner must call [dispose].
  final ui.Image? image;

  /// Color at a pixel, clamped to the frame.
  Color colorAt(int x, int y) {
    final int index = (y.clamp(0, height - 1) * width + x.clamp(0, width - 1)) * 4;
    return Color.fromARGB(255, pixels[index], pixels[index + 1], pixels[index + 2]);
  }

  void dispose() => image?.dispose();
}

/// Reads pixels of the app without the FlutterLens UI on top.
class FrameSampler {
  /// Placed on the [RepaintBoundary] around the app.
  final GlobalKey boundaryKey = GlobalKey(debugLabel: 'FlutterLens capture');

  /// Captures the current frame.
  ///
  /// Returns null when there is nothing to read yet. Throws when the renderer
  /// cannot provide pixels.
  Future<SampledFrame?> capture({required double pixelRatio, bool keepImage = false}) async {
    final RenderObject? boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize || boundary.size.isEmpty) {
      return null;
    }
    // toImage() asserts on a boundary that still has to paint. That is normal
    // between frames and does not mean the renderer is unsupported.
    bool needsPaint = false;
    assert(() {
      needsPaint = boundary.debugNeedsPaint;
      return true;
    }());
    if (needsPaint) {
      return null;
    }

    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    bool isImageKept = false;
    try {
      final ByteData? data = await image.toByteData();
      if (data == null) {
        return null;
      }
      isImageKept = keepImage;
      return SampledFrame(
        pixels: data.buffer.asUint8List(),
        width: image.width,
        height: image.height,
        image: keepImage ? image : null,
      );
    } finally {
      if (!isImageKept) {
        image.dispose();
      }
    }
  }
}
