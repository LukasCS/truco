/// Plays whole matches between computer players and checks the rules
/// engine's bookkeeping after every move. Used by the tests and by
/// tool/simulate.dart to produce the numbers in the README.
library;

import 'bot.dart';
import 'cards.dart';
import 'game.dart';
import 'view.dart';

class SimResult {
  int matches = 0;
  final List<int> wins = [0, 0];
  int hands = 0;
  int actions = 0;
  int violations = 0;
  final List<String> problems = [];
}

typedef BotFactory = Bot Function(int seed);

SimResult simulate({
  required int matches,
  required BotFactory player0,
  required BotFactory player1,
  RuleConfig rules = const RuleConfig(),
  int seed = 1,
}) {
  final r = SimResult();
  for (var m = 0; m < matches; m++) {
    final s = seed * 100003 + m;
    // Alternate who deals first so neither seat has an advantage.
    final g = TrucoGame(rules: rules, seed: s, dealer: m % 2);
    final bots = [player0(s * 2 + 1), player1(s * 2 + 2)];
    var lastScore = [0, 0];
    var steps = 0;
    while (g.phase != Phase.matchOver) {
      final p = g.actor ?? 0;
      final a = bots[p].choose(PlayerView(g.viewFor(p)));
      g.apply(p, a);
      r.actions++;
      steps++;
      _check(g, lastScore, r);
      lastScore = [...g.score];
      if (steps > 20000) {
        r.violations++;
        r.problems.add('match $m did not end');
        break;
      }
    }
    r.matches++;
    r.hands += g.handNumber;
    if (g.matchWinner != null) r.wins[g.matchWinner!]++;
  }
  return r;
}

void _check(TrucoGame g, List<int> last, SimResult r) {
  void fail(String what) {
    r.violations++;
    if (r.problems.length < 20) r.problems.add(what);
  }

  for (final p in [0, 1]) {
    if (g.score[p] < last[p]) fail('score went down');
    final played = g.tricks.map((t) => t.cards[p]).whereType<Card>().toList();
    final inHand = g.hands[p];
    if (played.length + inHand.length != 3) fail('player $p holds a wrong number of cards');
    for (final c in [...played, ...inHand]) {
      if (!g.dealt[p].contains(c)) fail('player $p used a card not dealt to them');
    }
  }
  final all = {...g.dealt[0], ...g.dealt[1]};
  if (all.length != 6) fail('the same card was dealt twice');
  if (g.phase == Phase.playing && g.actor == null) fail('nobody can move');
  if (g.phase == Phase.matchOver && g.score[g.matchWinner!] < g.rules.target) {
    fail('match ended below the target');
  }
}
