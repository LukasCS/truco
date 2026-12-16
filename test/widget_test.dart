import 'package:material_ui/material_ui.dart' hide Action;
import 'package:flutter_test/flutter_test.dart';
import 'package:truco/engine/actions.dart';
import 'package:truco/engine/game.dart';
import 'package:truco/main.dart';
import 'package:truco/ui/controllers.dart';
import 'package:truco/ui/table_screen.dart';

Widget wrap(Widget w) => MaterialApp(home: w);

void main() {
  testWidgets('home screen offers the three ways to play', (tester) async {
    await tester.pumpWidget(const TrucoApp());
    expect(find.text('Truco chileno'), findsOneWidget);
    expect(find.byKey(const Key('vs-computer')), findsOneWidget);
    expect(find.byKey(const Key('pass-and-play')), findsOneWidget);
    expect(find.byKey(const Key('online')), findsOneWidget);
  });

  testWidgets('against the computer: tapping a card plays it and the computer answers', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = VsComputerController(const RuleConfig(flor: false), fixedSeed: 4, botDelay: const Duration(milliseconds: 10));
    await tester.pumpWidget(wrap(TableScreen(controller: c)));
    await tester.pump(const Duration(milliseconds: 50));

    var guard = 0;
    while (c.game.handNumber == 1 && c.game.phase == Phase.playing && guard++ < 20) {
      if (c.game.actor == 0) {
        final legal = c.view.legal;
        final play = legal.whereType<PlayCard>().toList();
        if (play.isNotEmpty) {
          await tester.tap(find.byKey(Key('hand-${play.first.card.id}')));
        } else {
          await tester.tap(find.byKey(Key('action-${legal.first.label}')));
        }
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.game.phase, anyOf(Phase.handOver, Phase.matchOver));
    expect((tester.widget<Text>(find.byKey(const Key('status')))).data, contains('gana'));
    await tester.tap(find.byKey(const Key('action-Siguiente mano')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(c.game.handNumber, 2);
    c.dispose();
  });

  testWidgets('pass and play hides the cards between turns', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = PassAndPlayController(const RuleConfig(flor: false), fixedSeed: 21);
    await tester.pumpWidget(wrap(TableScreen(controller: c)));
    final first = c.seat;
    final card = c.view.legal.whereType<PlayCard>().first.card;
    await tester.tap(find.byKey(Key('hand-${card.id}')));
    await tester.pump();
    expect(c.seat, 1 - first);
    expect(find.byKey(const Key('uncover')), findsOneWidget);
    await tester.tap(find.byKey(const Key('uncover')));
    await tester.pump();
    expect(find.byKey(const Key('uncover')), findsNothing);
    expect((tester.widget<Text>(find.byKey(const Key('status')))).data, 'Tu turno, Jugador ${2 - first}.');
  });

  testWidgets('an envido call shows Quiero and No quiero to the other player', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = PassAndPlayController(const RuleConfig(flor: false), fixedSeed: 21);
    await tester.pumpWidget(wrap(TableScreen(controller: c)));
    await tester.tap(find.byKey(const Key('action-Envido')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('uncover')));
    await tester.pump();
    expect((tester.widget<Text>(find.byKey(const Key('status')))).data, contains('canta Envido'));
    expect(find.byKey(const Key('action-Quiero')), findsOneWidget);
    expect(find.byKey(const Key('action-No quiero')), findsOneWidget);
  });

  test('an invitation link carries the connection code', () {
    expect(joinCodeFromUrl(Uri.parse('https://lukascs.github.io/truco/#join=TRUCO1:abc')), 'TRUCO1:abc');
    expect(joinCodeFromUrl(Uri.parse('https://lukascs.github.io/truco/')), isNull);
  });
}
