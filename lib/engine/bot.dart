/// Computer players. They decide only from a [PlayerView], the same
/// information a human player sees on the screen.
library;

import 'actions.dart';
import 'cards.dart';
import 'view.dart';

abstract class Bot {
  Action choose(PlayerView v);
}

/// Picks any legal move at random. Used as a baseline in measurements.
class RandomBot implements Bot {
  final SeededRandom rng;
  RandomBot(int seed) : rng = SeededRandom(seed);
  @override
  Action choose(PlayerView v) {
    final legal = v.legal;
    return legal[rng.nextInt(legal.length)];
  }
}

/// A rule-of-thumb player: sings envido with good points, calls truco with
/// strong cards (and bluffs now and then), and plays the cheapest winning card.
class HeuristicBot implements Bot {
  final SeededRandom rng;
  final double bluff;
  HeuristicBot(int seed, {this.bluff = 0.08}) : rng = SeededRandom(seed);

  @override
  Action choose(PlayerView v) {
    final legal = v.legal;
    bool can(Action a) => legal.contains(a);
    if (can(const Redeal(true))) return const Redeal(true);
    if (can(const NextHand())) return const NextHand();

    final envido = envidoOf(v.dealt);
    final answering = v.callToAnswer;

    // Answering an envido call.
    if (answering != null && isEnvidoCall(answering)) {
      if (answering == CallKind.faltaEnvido) return Respond(envido >= 30);
      if (envido >= 32 && can(const Call(CallKind.realEnvido))) {
        return const Call(CallKind.realEnvido);
      }
      if (envido >= 27 || (envido >= 24 && rng.nextDouble() < 0.25)) {
        return const Respond(true);
      }
      return const Respond(false);
    }

    final strength = _trucoStrength(v);

    // Answering a truco call.
    if (answering != null) {
      if (envido >= 28 && can(const Call(CallKind.envido))) {
        return const Call(CallKind.envido);
      }
      final level = trucoLevelOf(answering);
      if (level < 4 && strength > 0.8 && can(Call(trucoCallForLevel(level + 1)))) {
        return Call(trucoCallForLevel(level + 1));
      }
      final need = 0.35 + 0.1 * (level - 2);
      return Respond(strength >= need || rng.nextDouble() < bluff);
    }

    // Own turn: maybe start envido.
    if (envido >= 31 && can(const Call(CallKind.realEnvido))) {
      return const Call(CallKind.realEnvido);
    }
    if (envido >= 27 && can(const Call(CallKind.envido)) && rng.nextDouble() < 0.85) {
      return const Call(CallKind.envido);
    }

    // Maybe call or raise truco.
    final next = v.trucoLevel < 4 ? Call(trucoCallForLevel(v.trucoLevel + 1)) : null;
    if (next != null && can(next)) {
      final threshold = 0.6 + 0.08 * (v.trucoLevel - 1);
      if (strength >= threshold || rng.nextDouble() < bluff / 2) return next;
    }

    // Play a card.
    final hand = [...v.hand]..sort((a, b) => a.power.compareTo(b.power));
    if (hand.isEmpty) return legal.first;
    final trick = v.tricks.last;
    final oppCard = trick.cards[v.opp];
    if (oppCard != null) {
      for (final c in hand) {
        if (c.power > oppCard.power) return PlayCard(c);
      }
      for (final c in hand) {
        if (c.power == oppCard.power && _wonEarlier(v)) return PlayCard(c);
      }
      return PlayCard(hand.first);
    }
    // Leading: close the hand with the best card after winning a trick,
    // otherwise lead the middle card and keep the best one back.
    if (_wonEarlier(v)) return PlayCard(hand.last);
    if (hand.length == 3) return PlayCard(hand[1]);
    return PlayCard(hand.last);
  }

  bool _wonEarlier(PlayerView v) =>
      v.tricks.any((t) => t.winner == v.you);

  /// A rough 0..1 estimate of the chance to win the hand.
  double _trucoStrength(PlayerView v) {
    final wins = v.tricks.where((t) => t.winner == v.you).length;
    final losses = v.tricks.where((t) => t.winner == v.opp).length;
    final cards = v.hand;
    if (cards.isEmpty) return wins > losses ? 1 : 0;
    final best = cards.map((c) => c.power).reduce((a, b) => a > b ? a : b);
    final avg = cards.map((c) => c.power).reduce((a, b) => a + b) / cards.length;
    var s = 0.55 * (best / 14) + 0.25 * (avg / 14) + 0.25 * wins - 0.3 * losses;
    final oppCard = v.tricks.last.cards[v.opp];
    if (oppCard != null) s += best > oppCard.power ? 0.2 : -0.3;
    return s.clamp(0, 1).toDouble();
  }
}
