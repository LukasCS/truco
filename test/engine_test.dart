import 'package:flutter_test/flutter_test.dart';
import 'package:truco/engine/actions.dart';
import 'package:truco/engine/cards.dart';
import 'package:truco/engine/game.dart';

Card c(String id) => Card.parse(id);
List<Card> h(String ids) => ids.split(' ').map(c).toList();

/// A game where player 0 is mano (dealer = 1), with fixed hands.
TrucoGame fixed(String p0, String p1, {RuleConfig rules = const RuleConfig(flor: false)}) {
  final g = TrucoGame(rules: rules, seed: 7, dealer: 1);
  g.setHandsForTest(h(p0), h(p1));
  return g;
}

void play(TrucoGame g, int p, String id) => g.apply(p, PlayCard(c(id)));

void main() {
  group('deck', () {
    test('has 40 different cards and no 8s or 9s', () {
      final d = fullDeck();
      expect(d.length, 40);
      expect(d.toSet().length, 40);
      expect(d.where((x) => x.rank == 8 || x.rank == 9), isEmpty);
    });

    test('card order follows the truco ranking', () {
      final order = h('1-espada 1-basto 7-espada 7-oro 3-copa 2-oro 1-copa 12-basto 11-oro 10-copa 7-copa 6-oro 5-basto 4-espada');
      for (var i = 0; i + 1 < order.length; i++) {
        expect(order[i].power, greaterThan(order[i + 1].power), reason: '${order[i]} > ${order[i + 1]}');
      }
      expect(c('1-oro').power, c('1-copa').power);
      expect(c('7-basto').power, c('7-copa').power);
    });

    test('the same seed deals the same cards', () {
      final a = TrucoGame(seed: 42), b = TrucoGame(seed: 42), x = TrucoGame(seed: 43);
      expect(a.dealt, b.dealt);
      expect(a.dealt, isNot(x.dealt));
    });
  });

  group('envido points', () {
    test('two of a suit add 20', () {
      expect(envidoOf(h('7-oro 6-oro 1-espada')), 33);
      expect(envidoOf(h('10-copa 12-copa 3-oro')), 20);
    });
    test('no pair: highest card, faces count 0', () {
      expect(envidoOf(h('7-oro 5-copa 2-espada')), 7);
      expect(envidoOf(h('10-oro 11-copa 12-espada')), 0);
    });
    test('three of a suit use the best two', () {
      expect(envidoOf(h('7-basto 6-basto 5-basto')), 33);
      expect(hasFlor(h('7-basto 6-basto 5-basto')), isTrue);
      expect(florOf(h('7-basto 6-basto 5-basto')), 38);
    });
  });

  group('tricks', () {
    test('two tricks win the hand', () {
      final g = fixed('3-oro 2-oro 4-copa', '12-oro 11-oro 5-copa');
      play(g, 0, '3-oro');
      play(g, 1, '12-oro');
      play(g, 0, '2-oro');
      play(g, 1, '11-oro');
      expect(g.handWinner, 0);
      expect(g.score, [1, 0]);
      expect(g.phase, Phase.handOver);
    });

    test('tie in the first trick: the second trick decides', () {
      final g = fixed('3-oro 4-copa 5-espada', '3-copa 12-oro 6-oro');
      play(g, 0, '3-oro');
      play(g, 1, '3-copa');
      expect(g.tricks.first.winner, -1);
      expect(g.turn, 0, reason: 'after a tie the same player leads');
      play(g, 0, '4-copa');
      play(g, 1, '12-oro');
      expect(g.handWinner, 1);
    });

    test('win then tie: the first trick decides', () {
      final g = fixed('1-espada 4-copa 5-espada', '3-copa 4-oro 6-oro');
      play(g, 0, '1-espada');
      play(g, 1, '3-copa');
      play(g, 0, '4-copa');
      play(g, 1, '4-oro');
      expect(g.handWinner, 0);
    });

    test('win, loss, tie: the first trick decides', () {
      final g = fixed('1-espada 4-copa 5-espada', '3-copa 12-oro 5-oro');
      play(g, 0, '1-espada');
      play(g, 1, '3-copa');
      play(g, 0, '4-copa');
      play(g, 1, '12-oro');
      play(g, 1, '5-oro');
      play(g, 0, '5-espada');
      expect(g.handWinner, 0);
    });

    test('three ties go to the mano', () {
      final g = fixed('3-oro 4-copa 5-espada', '3-copa 4-oro 5-oro');
      play(g, 0, '3-oro');
      play(g, 1, '3-copa');
      play(g, 0, '4-copa');
      play(g, 1, '4-oro');
      play(g, 0, '5-espada');
      play(g, 1, '5-oro');
      expect(g.handWinner, 0);
      expect(g.mano, 0);
    });

    test('playing out of turn is refused', () {
      final g = fixed('3-oro 4-copa 5-espada', '3-copa 4-oro 5-oro');
      expect(() => play(g, 1, '3-copa'), throwsA(isA<IllegalAction>()));
      expect(() => play(g, 0, '3-copa'), throwsA(isA<IllegalAction>()));
    });
  });

  group('envido', () {
    test('accepted envido goes to the higher points', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.envido));
      expect(g.actor, 1);
      g.apply(1, const Respond(true));
      expect(g.score, [2, 0]);
      expect(g.actor, 0, reason: 'play returns to the mano');
    });

    test('a tie goes to the mano', () {
      final g = fixed('7-oro 6-oro 4-copa', '7-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.envido));
      g.apply(1, const Respond(true));
      expect(g.score, [2, 0]);
    });

    test('a refused first call gives 1 point', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-basto 4-oro');
      g.apply(0, const Call(CallKind.envido));
      g.apply(1, const Respond(false));
      expect(g.score, [1, 0]);
    });

    test('envido, envido, real envido: accepted 7, refused 4', () {
      final a = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      a.apply(0, const Call(CallKind.envido));
      a.apply(1, const Call(CallKind.envido));
      a.apply(0, const Call(CallKind.realEnvido));
      a.apply(1, const Respond(true));
      expect(a.score, [7, 0]);

      final b = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      b.apply(0, const Call(CallKind.envido));
      b.apply(1, const Call(CallKind.envido));
      b.apply(0, const Call(CallKind.realEnvido));
      b.apply(1, const Respond(false));
      expect(b.score, [4, 0]);
    });

    test('a third envido is not allowed', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.envido));
      g.apply(1, const Call(CallKind.envido));
      expect(g.legalActions(0), isNot(contains(const Call(CallKind.envido))));
    });

    test('falta envido is worth what the leader needs to win', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.score[0] = 10;
      g.score[1] = 22;
      g.apply(0, const Call(CallKind.faltaEnvido));
      expect(g.faltaValue, 8);
      g.apply(1, const Respond(true));
      expect(g.score, [18, 22]);
    });

    test('no envido after playing a card or after an accepted truco', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      play(g, 0, '4-copa');
      expect(g.legalActions(0), isEmpty);
      expect(g.legalActions(1), contains(const Call(CallKind.envido)));
      g.apply(1, const Call(CallKind.truco));
      g.apply(0, const Respond(true));
      expect(g.legalActions(1), isNot(contains(const Call(CallKind.envido))));
    });

    test('"the envido comes first": truco can be answered with envido', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      expect(g.legalActions(1), contains(const Call(CallKind.envido)));
      g.apply(1, const Call(CallKind.envido));
      g.apply(0, const Respond(true));
      expect(g.score, [2, 0]);
      expect(g.actor, 1, reason: 'the truco call is still waiting');
      expect(g.pendingTruco, CallKind.truco);
      g.apply(1, const Respond(true));
      expect(g.trucoLevel, 2);
    });
  });

  group('truco', () {
    test('refused truco gives the caller 1 point and ends the hand', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Respond(false));
      expect(g.score, [1, 0]);
      expect(g.phase, Phase.handOver);
    });

    test('raise while answering, refused retruco gives 2', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Call(CallKind.retruco));
      expect(g.trucoLevel, 2);
      g.apply(0, const Respond(false));
      expect(g.score, [0, 2]);
    });

    test('only the player who accepted may raise next', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Respond(true));
      expect(g.legalActions(0), isNot(contains(const Call(CallKind.retruco))));
      play(g, 0, '4-copa');
      expect(g.legalActions(1), contains(const Call(CallKind.retruco)));
    });

    test('accepted vale cuatro is worth 4', () {
      final g = fixed('1-espada 1-basto 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Call(CallKind.retruco));
      g.apply(0, const Call(CallKind.valeCuatro));
      g.apply(1, const Respond(true));
      play(g, 0, '1-espada');
      play(g, 1, '5-copa');
      play(g, 0, '1-basto');
      play(g, 1, '6-copa');
      expect(g.score, [4, 0]);
      expect(g.legalActions(0), isNot(contains(const Call(CallKind.valeCuatro))));
    });

    test('going to the mazo gives the rival the current truco value', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Respond(true));
      g.apply(0, const Fold());
      expect(g.score, [0, 2]);
    });
  });

  group('flor and three 4s', () {
    test('one flor scores 3 and blocks envido', () {
      final g = fixed('7-oro 6-oro 4-oro', '5-copa 6-copa 4-basto', rules: const RuleConfig(flor: true));
      expect(g.score, [3, 0]);
      expect(g.legalActions(0), isNot(contains(const Call(CallKind.envido))));
    });

    test('two flores: the higher one scores 6', () {
      final g = fixed('1-oro 2-oro 4-oro', '5-copa 6-copa 7-copa', rules: const RuleConfig(flor: true));
      expect(g.score, [0, 6]);
    });

    test('without the flor rule three of a suit is only envido', () {
      final g = fixed('7-oro 6-oro 4-oro', '5-copa 6-copa 4-basto');
      expect(g.score, [0, 0]);
      expect(g.legalActions(0), contains(const Call(CallKind.envido)));
    });

    test('cambio de mano: three 4s may ask for a new deal', () {
      final g = TrucoGame(rules: const RuleConfig(), seed: 3, dealer: 1);
      g.setHandsForTest(h('4-oro 4-copa 4-espada'), h('5-copa 6-copa 7-basto'));
      // setHandsForTest skips the offer, so start it the way a deal does.
      g.phase = Phase.redealOffer;
      g.redealOfferTo = 0;
      expect(g.legalActions(0), [const Redeal(true), const Redeal(false)]);
      g.apply(0, const Redeal(true));
      expect(g.handNumber, 1, reason: 'the same hand is dealt again');
      expect(g.dealt[0], isNot(h('4-oro 4-copa 4-espada')));
    });

    test('flor negra: three 4s score 3 when that rule is chosen', () {
      final g = fixed('4-oro 4-copa 4-espada', '5-copa 6-basto 7-oro',
          rules: const RuleConfig(flor: true, fourFours: FourFoursRule.florNegra));
      expect(g.score, [3, 0]);
    });
  });

  group('match', () {
    test('ends when a player reaches the target', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.score[0] = 14;
      g.apply(0, const Call(CallKind.truco));
      g.apply(1, const Respond(false));
      expect(g.score[0], 15);
      expect(g.phase, Phase.handOver, reason: 'target is 30');

      final s = TrucoGame(rules: const RuleConfig(target: 15, flor: false), seed: 9, dealer: 1);
      s.setHandsForTest(h('7-oro 6-oro 4-copa'), h('5-copa 6-copa 4-oro'));
      s.score[0] = 14;
      s.apply(0, const Call(CallKind.truco));
      s.apply(1, const Respond(false));
      expect(s.phase, Phase.matchOver);
      expect(s.matchWinner, 0);
      expect(s.legalActions(0), isEmpty);
      expect(s.legalActions(1), isEmpty);
    });

    test('next hand swaps the dealer', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      g.apply(0, const Fold());
      expect(g.legalActions(1), [const NextHand()]);
      g.apply(1, const NextHand());
      expect(g.dealer, 0);
      expect(g.mano, 1);
      expect(g.handNumber, 2);
    });

    test('a player view hides the rival cards until the hand ends', () {
      final g = fixed('7-oro 6-oro 4-copa', '5-copa 6-copa 4-oro');
      final v = g.viewFor(0);
      expect(v['oppDealt'], isNull);
      expect(v.toString(), isNot(contains('5-copa')));
      g.apply(0, const Fold());
      expect(g.viewFor(0)['oppDealt'], ['5-copa', '6-copa', '4-oro']);
    });
  });
}
