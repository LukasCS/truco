// Renders the real app widgets at 1280x800 with the real fonts and saves PNGs
// to shots/. Run: flutter test test_screens/screenshots_test.dart
// (These are pictures made by Flutter's own renderer in a test, not by a browser.)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Action;
import 'package:truco/engine/actions.dart';
import 'package:truco/engine/game.dart';
import 'package:truco/main.dart';
import 'package:truco/ui/controllers.dart';
import 'package:truco/ui/rules_screen.dart';
import 'package:truco/ui/table_screen.dart';

Future<void> loadFonts() async {
  final roboto = FontLoader('Roboto');
  for (final f in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(Future.value(ByteData.sublistView(File('fonts/Roboto-$f.ttf').readAsBytesSync())));
  }
  await roboto.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File('$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

final shotKey = GlobalKey();

Future<void> snap(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('shots').createSync();
    File('shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget framed(Widget w) => RepaintBoundary(key: shotKey, child: w);

void main() {
  setUpAll(loadFonts);

  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(1280, 800);
    binding.platformDispatcher.views.first.devicePixelRatio = 1;
  });

  testWidgets('home', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(framed(const TrucoApp()));
    await snap(tester, '1-home');
  });

  testWidgets('table during a hand against the computer', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    final c = VsComputerController(const RuleConfig(), fixedSeed: 31, botDelay: const Duration(milliseconds: 5));
    await tester.pumpWidget(framed(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto', colorSchemeSeed: const Color(0xFF1F5B3A)),
        home: TableScreen(controller: c))));
    // Play until one trick is complete, with envido sung if it is allowed.
    var guard = 0;
    while (c.game.tricks.length < 2 && c.game.phase == Phase.playing && guard++ < 30) {
      if (c.game.actor == 0) {
        final legal = c.view.legal;
        if (legal.contains(const Call(CallKind.envido))) {
          c.act(const Call(CallKind.envido));
        } else if (legal.contains(const Respond(true))) {
          c.act(const Respond(true));
        } else {
          c.act(legal.whereType<PlayCard>().last);
        }
      }
      await tester.pump(const Duration(milliseconds: 20));
    }
    // Then call truco so the computer has to answer.
    await snap(tester, '2-table-first-trick');
    if (c.game.actor == 0 && c.view.legal.contains(const Call(CallKind.truco))) {
      c.act(const Call(CallKind.truco));
      await tester.pump(const Duration(milliseconds: 20));
    }
    c.dispose();
  });

  testWidgets('answering a truco call', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    final c = PassAndPlayController(const RuleConfig(), fixedSeed: 21);
    await tester.pumpWidget(framed(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto', colorSchemeSeed: const Color(0xFF1F5B3A)),
        home: TableScreen(controller: c))));
    c.act(c.view.legal.whereType<PlayCard>().first);
    c.uncover();
    c.act(const Call(CallKind.truco));
    c.uncover();
    await snap(tester, '3-truco-call');
    c.act(const Respond(true));
    await tester.pump();
    await snap(tester, '4-pass-and-play-cover');
  });

  testWidgets('end of a hand', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    final c = VsComputerController(const RuleConfig(), fixedSeed: 77, botDelay: const Duration(milliseconds: 5));
    await tester.pumpWidget(framed(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto', colorSchemeSeed: const Color(0xFF1F5B3A)),
        home: TableScreen(controller: c))));
    var guard = 0;
    while (c.game.phase == Phase.playing && guard++ < 40) {
      if (c.game.actor == 0) {
        final legal = c.view.legal;
        c.act(legal.contains(const Respond(true)) ? const Respond(true) : legal.whereType<PlayCard>().first);
      }
      await tester.pump(const Duration(milliseconds: 20));
    }
    await snap(tester, '5-hand-over');
    c.dispose();
  });

  testWidgets('rules', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(framed(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto'),
        home: const RulesScreen())));
    await snap(tester, '6-rules');
  });
}
