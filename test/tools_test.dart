import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/state/debug_tools_state.dart';
import 'package:flutter_debug_tools/src/utils/frame_sampler.dart';
import 'package:flutter_debug_tools/src/view/debug_animation_highlight_overlay.dart';
import 'package:flutter_debug_tools/src/view/debug_frame_timing_hud.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FrameStats', () {
    test('reports the real frame rate and counts slow frames', () {
      final FrameStats stats = FrameStats()..refreshRate = 120;
      for (int i = 0; i < 20; i++) {
        stats.add(vsyncStart: i * 16.667, cost: i == 5 ? 12 : 4);
      }
      expect(stats.fps, closeTo(60, 0.1));
      // 12 ms fits a 60 Hz budget but not a 120 Hz one.
      expect(stats.jankyFrames, 1);
      expect(stats.worstMs, 12);
    });

    test('idle time does not count as a low frame rate', () {
      final FrameStats stats = FrameStats()
        ..add(vsyncStart: 0, cost: 2)
        ..add(vsyncStart: 5000, cost: 2);
      expect(stats.fps, isNull);
    });

    test('an unknown refresh rate falls back to 60 Hz', () {
      expect((FrameStats()..refreshRate = 0).budgetMs, closeTo(16.67, 0.01));
    });
  });

  group('MotionHeatmap', () {
    SampledFrame frame({bool isTopLeftLit = false}) {
      final Uint8List pixels = Uint8List(48 * 80 * 4);
      if (isTopLeftLit) {
        for (int y = 0; y < 2; y++) {
          for (int x = 0; x < 2; x++) {
            pixels[(y * 48 + x) * 4] = 255;
          }
        }
      }
      return SampledFrame(pixels: pixels, width: 48, height: 80);
    }

    test('heats up only where pixels changed, then cools down', () {
      final MotionHeatmap heatmap = MotionHeatmap()
        ..add(frame(), threshold: 18, decay: 0.3)
        ..add(frame(isTopLeftLit: true), threshold: 18, decay: 0.3);
      expect(heatmap.heat.first, 1);
      expect(heatmap.heat.skip(1).every((double value) => value == 0), isTrue);

      heatmap.add(frame(isTopLeftLit: true), threshold: 18, decay: 0.3);
      expect(heatmap.heat.first, closeTo(0.7, 0.001));
    });

    test('a new frame size starts over', () {
      final MotionHeatmap heatmap = MotionHeatmap()
        ..add(frame(), threshold: 18, decay: 0.3)
        ..add(
          SampledFrame(pixels: Uint8List(10 * 10 * 4), width: 10, height: 10),
          threshold: 18,
          decay: 0.3,
        );
      expect(heatmap.columns, 10);
      expect(heatmap.rows, 10);
    });
  });

  test('SampledFrame clamps to its edges', () {
    final SampledFrame frame = SampledFrame(
      pixels: Uint8List.fromList(<int>[1, 2, 3, 255, 4, 5, 6, 255]),
      width: 2,
      height: 1,
    );
    expect(frame.colorAt(-5, -5), const Color(0xFF010203));
    expect(frame.colorAt(99, 99), const Color(0xFF040506));
  });

  test('stored animation settings outside the range are clamped', () {
    const AnimationSettings defaults = AnimationSettings();
    expect(defaults.copyWith(speed: 0).speed, AnimationSettings.minSpeed);
    expect(defaults.copyWith(highlightIntervalMs: 1).highlightIntervalMs, 60);
    expect(AnimationCurvePreset.fromId('gone'), AnimationCurvePreset.system);
  });
}
