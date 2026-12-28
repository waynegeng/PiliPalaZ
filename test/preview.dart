import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadPreviewFonts() async {
  if (Platform.environment['PILIPALAZ_PREVIEW_DIR'] == null) return;
  Future<void> load(String name, String path) {
    final loader = FontLoader(name)
      ..addFont(File(path)
          .readAsBytes()
          .then((bytes) => ByteData.sublistView(bytes)));
    return loader.load();
  }

  await load('Roboto', 'C:/Windows/Fonts/msyh.ttc');
  await load('MaterialIcons',
      '../flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  final icons = await rootBundle
      .load('packages/cupertino_icons/assets/CupertinoIcons.ttf');
  await (FontLoader('packages/cupertino_icons/CupertinoIcons')
        ..addFont(Future.value(icons)))
      .load();
}

Future<void> screenshot(WidgetTester tester, GlobalKey key, String name) async {
  final dir = Platform.environment['PILIPALAZ_PREVIEW_DIR'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject() as RenderRepaintBoundary)
            .toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(dir).createSync(recursive: true);
    File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}
