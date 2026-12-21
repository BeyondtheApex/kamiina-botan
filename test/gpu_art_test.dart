import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:launcher_sdk/astc.dart';
import 'package:search_home/folio/motion.dart';

class _Owner implements TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

void check(bool ok, String message) {
  if (!ok) throw StateError(message);
}

void invalid(ByteData bytes) {
  try {
    astcSize(bytes);
  } on FormatException {
    return;
  }
  throw StateError('Invalid ASTC accepted');
}

Future<void> checkArtwork() async {
  var total = 0;
  for (final role in ['ibuki', 'botan']) {
    for (var i = 0; i < 6; i++) {
      final stem = 'assets/folio/$role-$i';
      try {
        final data = await rootBundle.load('$stem.astc');
        final size = astcSize(data);
        total += data.lengthInBytes - 16;
        final buffer = await rootBundle.loadBuffer('$stem.webp');
        try {
          final fallback = await ui.ImageDescriptor.encoded(buffer);
          try {
            check(
              size == (fallback.width, fallback.height),
              'ASTC and WebP dimensions differ',
            );
          } finally {
            fallback.dispose();
          }
        } finally {
          buffer.dispose();
        }
      } catch (error) {
        throw StateError('$stem: $error');
      }
    }
  }
  print('12 ASTC and WebP pairs checked, $total compressed bytes');
}

Future<void> main() async {
  try {
    final bytes = ByteData(48)
      ..setUint32(0, 0x5ca1ab13, Endian.little)
      ..setUint16(4, 0x0404)
      ..setUint8(6, 1)
      ..setUint8(7, 8)
      ..setUint8(10, 4)
      ..setUint8(13, 1);
    check(astcSize(bytes) == (8, 4), 'Incorrect ASTC extent');
    invalid(ByteData.sublistView(bytes, 0, 15));
    invalid(ByteData.sublistView(bytes, 0, 47));
    for (final i in [0, 4, 6, 7, 10, 13]) {
      final value = bytes.getUint8(i);
      bytes.setUint8(i, 0);
      invalid(bytes);
      bytes.setUint8(i, value);
    }
    WidgetsFlutterBinding.ensureInitialized();
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await checkArtwork();
    for (final paper in [true, false]) {
      final m = Motion(paper, _Owner());
      for (final linked in [false, true]) {
        m.paired = linked;
        for (final page in [PageId.today, PageId.search, PageId.drawer]) {
          m.jump(page, .8);
          m.settle(1);
          final hidden = paper && linked && page != PageId.drawer;
          check(
            m.tick.isActive != hidden,
            'Unexpected tick for $page $paper $linked',
          );
          m.settle(0);
          check(m.tick.isActive, 'Reversal did not wake $page');
        }
      }
      m.dispose();
    }
    print('Folio texture and occlusion checks passed');
    exit(0);
  } catch (error, stack) {
    print('$error\n$stack');
    exit(1);
  }
}
