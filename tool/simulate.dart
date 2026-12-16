// ignore_for_file: avoid_print
// Plays computer-vs-computer matches and prints the results as JSON.
// Usage: dart run tool/simulate.dart [matches]
import 'dart:convert';

import 'package:truco/engine/bot.dart';
import 'package:truco/engine/game.dart';
import 'package:truco/engine/sim.dart';

void main(List<String> args) {
  final n = args.isEmpty ? 1000 : int.parse(args.first);
  final sw = Stopwatch()..start();
  final smartVsRandom = simulate(
      matches: n, player0: (s) => HeuristicBot(s), player1: (s) => RandomBot(s), seed: 11);
  final smartVsSmart = simulate(
      matches: n, player0: (s) => HeuristicBot(s), player1: (s) => HeuristicBot(s), seed: 12);
  final noFlor = simulate(
      matches: n,
      player0: (s) => HeuristicBot(s),
      player1: (s) => RandomBot(s),
      rules: const RuleConfig(flor: false, fourFours: FourFoursRule.florNegra),
      seed: 13);
  sw.stop();
  Map<String, Object> out(SimResult r) => {
        'matches': r.matches,
        'wins': r.wins,
        'hands': r.hands,
        'actions': r.actions,
        'rule_violations': r.violations,
        'problems': r.problems,
      };
  print(const JsonEncoder.withIndent('  ').convert({
    'smart_vs_random': out(smartVsRandom),
    'smart_vs_smart': out(smartVsSmart),
    'smart_vs_random_no_flor_flor_negra': out(noFlor),
    'smart_win_rate_vs_random': smartVsRandom.wins[0] / smartVsRandom.matches,
    'seconds': sw.elapsedMilliseconds / 1000,
  }));
}
