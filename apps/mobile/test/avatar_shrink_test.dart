import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/avatar_image.dart';

/// A solid square PNG of the given size, as a phone camera would hand over.
Future<Uint8List> png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = const ui.Color(0xFFC74C2B),
  );
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  test('a big camera photo is scaled down before it leaves the phone', () async {
    final original = await png(2400, 2400);
    final shrunk = await shrinkAvatar(original);
    final codec = await ui.instantiateImageCodec(shrunk);
    final frame = await codec.getNextFrame();

    expect(frame.image.width, 1024);
    expect(frame.image.height, 1024);
    expect(shrunk.length, lessThan(2 * 1024 * 1024));
  });

  test('a small photo is left exactly as it is', () async {
    final original = await png(256, 256);
    final shrunk = await shrinkAvatar(original);

    expect(shrunk, same(original));
  });
}
