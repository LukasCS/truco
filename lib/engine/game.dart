/// The rules engine for two-player Chilean Truco. It has no Flutter imports,
/// so it runs in plain Dart tests, in the browser and on a phone.
library;

import 'actions.dart';
import 'cards.dart';

/// What to do when a player is dealt three 4s (the worst hand).
enum FourFoursRule {
  /// Normal play.
  none,

  /// "Cambio de mano": the player may ask for a new deal.
  cambioDeMano,

  /// "Flor negra": three 4s score like a flor worth 3 points.
  florNegra,
}

class RuleConfig {
  /// Points needed to win the match (30, or 15 for a short game).
  final int target;

  /// Whether flor (three cards of one suit) is played.
  final bool flor;
  final FourFoursRule fourFours;

  const RuleConfig({
    this.target = 30,
    this.flor = true,
    this.fourFours = FourFoursRule.cambioDeMano,
  });

  Map<String, Object?> toJson() =>
      {'target': target, 'flor': flor, 'fourFours': fourFours.name};

  static RuleConfig fromJson(Map<String, Object?> j) => RuleConfig(
        target: j['target'] as int,
        flor: j['flor'] as bool,
        fourFours: FourFoursRule.values.byName(j['fourFours'] as String),
      );
}

enum Phase { redealOffer, playing, handOver, matchOver }

/// One line of the game log. [player] is null for table messages.
class GameEvent {
  final int? player;
  final String text;
  const GameEvent(this.player, this.text);
  Map<String, Object?> toJson() => {'p': player, 'x': text};
  static GameEvent fromJson(Map<String, Object?> j) =>
      GameEvent(j['p'] as int?, j['x'] as String);
}

class Trick {
  final int leader;
  final List<Card?> cards = [null, null];

  /// Winning player, -1 for a tie ("parda"), null while not complete.
  int? winner;
  Trick(this.leader);

  bool get complete => cards[0] != null && cards[1] != null;

  Map<String, Object?> toJson() => {
        'lead': leader,
        'cards': [cards[0]?.id, cards[1]?.id],
        'winner': winner,
      };
}

class IllegalAction implements Exception {
  final String message;
  IllegalAction(this.message);
  @override
  String toString() => 'IllegalAction: $message';
}

class TrucoGame {
  final RuleConfig rules;
  final SeededRandom _rng;
  final List<int> score = [0, 0];
  final List<GameEvent> log = [];

  int dealer;
  int handNumber = 0;
  Phase phase = Phase.playing;

  final List<List<Card>> dealt = [[], []];
  final List<List<Card>> hands = [[], []];
  final List<Trick> tricks = [];
  int turn = 0;

  // Envido state.
  bool envidoDone = false;
  bool envidoBlocked = false; // a flor was shown this hand
  final List<CallKind> envidoCalls = [];
  int? envidoCaller;
  bool get envidoPending => envidoCalls.isNotEmpty && !envidoDone;

  // Truco state.
  int trucoLevel = 1;
  CallKind? pendingTruco;
  int? trucoCaller;

  /// Player allowed to raise the truco next (the one who accepted last).
  /// Null means either player may call truco.
  int? raiseRight;

  int? redealOfferTo;
  int? handWinner;
  int? matchWinner;

  /// Total points scored by each player in the current hand (for the summary).
  final List<int> handPoints = [0, 0];

  TrucoGame({this.rules = const RuleConfig(), int seed = 1, this.dealer = 1})
      : _rng = SeededRandom(seed) {
    _deal();
  }

  int get mano => 1 - dealer;
  int get rngState => _rng.state;

  // ---------------------------------------------------------------- dealing

  void _deal() {
    handNumber++;
    final deck = shuffledDeck(_rng);
    for (final p in [0, 1]) {
      dealt[p]
        ..clear()
        ..addAll(deck.sublist(p * 3, p * 3 + 3));
      hands[p]
        ..clear()
        ..addAll(dealt[p]);
    }
    tricks
      ..clear()
      ..add(Trick(mano));
    turn = mano;
    envidoDone = false;
    envidoBlocked = false;
    envidoCalls.clear();
    envidoCaller = null;
    trucoLevel = 1;
    pendingTruco = null;
    trucoCaller = null;
    raiseRight = null;
    handWinner = null;
    handPoints[0] = 0;
    handPoints[1] = 0;
    redealOfferTo = null;
    log.add(GameEvent(null, 'Mano $handNumber.'));
    log.add(GameEvent(dealer, 'reparte.'));

    if (rules.fourFours == FourFoursRule.cambioDeMano) {
      for (final p in [mano, dealer]) {
        if (isThreeFours(dealt[p])) {
          redealOfferTo = p;
          phase = Phase.redealOffer;
          return;
        }
      }
    }
    phase = Phase.playing;
    _scoreFlor();
  }

  static String _name(int p) => 'Jugador ${p + 1}';

  bool _countsAsFlor(int p) {
    if (hasFlor(dealt[p])) return true;
    return rules.fourFours == FourFoursRule.florNegra && isThreeFours(dealt[p]);
  }

  /// Flor value; flor negra (three 4s) loses to any real flor.
  int _florValue(int p) => hasFlor(dealt[p]) ? florOf(dealt[p]) : 0;

  void _scoreFlor() {
    if (!rules.flor) return;
    final holders = [0, 1].where(_countsAsFlor).toList();
    if (holders.isEmpty) return;
    envidoBlocked = true;
    if (holders.length == 1) {
      final p = holders.first;
      final negra = !hasFlor(dealt[p]);
      log.add(GameEvent(p, negra ? 'canta flor negra (tres cuatros).' : 'canta flor.'));
      _award(p, 3, negra ? 'flor negra' : 'flor');
    } else {
      final a = _florValue(0), b = _florValue(1);
      final w = a == b ? mano : (a > b ? 0 : 1);
      log.add(GameEvent(0, 'canta flor ($a).'));
      log.add(GameEvent(1, 'canta flor ($b).'));
      _award(w, 6, 'dos flores');
    }
  }

  void _award(int p, int points, String reason) {
    if (phase == Phase.matchOver) return;
    score[p] += points;
    handPoints[p] += points;
    log.add(GameEvent(p, 'suma $points por $reason. Puntaje ${score[0]} a ${score[1]}.'));
    if (score[p] >= rules.target) {
      phase = Phase.matchOver;
      matchWinner = p;
      log.add(GameEvent(p, 'gana el partido.'));
    }
  }

  /// Replaces the dealt cards; for tests that need a known hand.
  void setHandsForTest(List<Card> h0, List<Card> h1) {
    dealt[0]
      ..clear()
      ..addAll(h0);
    dealt[1]
      ..clear()
      ..addAll(h1);
    hands[0]
      ..clear()
      ..addAll(h0);
    hands[1]
      ..clear()
      ..addAll(h1);
    score[0] -= handPoints[0];
    score[1] -= handPoints[1];
    handPoints[0] = 0;
    handPoints[1] = 0;
    envidoBlocked = false;
    redealOfferTo = null;
    phase = Phase.playing;
    _scoreFlor();
  }

  // ---------------------------------------------------------------- queries

  /// Player who must act now, or null when the hand or match is over.
  int? get actor {
    switch (phase) {
      case Phase.redealOffer:
        return redealOfferTo;
      case Phase.handOver:
      case Phase.matchOver:
        return null;
      case Phase.playing:
        if (envidoPending) return 1 - envidoCaller!;
        if (pendingTruco != null) return 1 - trucoCaller!;
        return turn;
    }
  }

  bool _hasPlayedThisHand(int p) => tricks.any((t) => t.cards[p] != null);

  /// Envido may be started only during the first trick, by a player who has
  /// not played a card, once per hand, when no flor was shown and no truco
  /// has been accepted yet.
  bool _canStartEnvido(int p) =>
      !envidoDone &&
      envidoCalls.isEmpty &&
      !envidoBlocked &&
      tricks.length == 1 &&
      !_hasPlayedThisHand(p) &&
      trucoLevel == 1;

  int get faltaValue {
    final leader = score[0] >= score[1] ? score[0] : score[1];
    return rules.target - leader;
  }

  List<Action> legalActions(int p) {
    if (actor != p) {
      if (phase == Phase.handOver) return const [NextHand()];
      return const [];
    }
    if (phase == Phase.redealOffer) return const [Redeal(true), Redeal(false)];

    final out = <Action>[];
    if (envidoPending) {
      out.add(const Respond(true));
      out.add(const Respond(false));
      final last = envidoCalls.last;
      final envidos = envidoCalls.where((k) => k == CallKind.envido).length;
      if (last == CallKind.envido && envidos < 2) out.add(const Call(CallKind.envido));
      if (last == CallKind.envido) out.add(const Call(CallKind.realEnvido));
      if (last != CallKind.faltaEnvido) out.add(const Call(CallKind.faltaEnvido));
      return out;
    }
    if (pendingTruco != null) {
      out.add(const Respond(true));
      out.add(const Respond(false));
      final lvl = trucoLevelOf(pendingTruco!);
      if (lvl < 4) out.add(Call(trucoCallForLevel(lvl + 1)));
      // "El envido va primero": the first truco can be answered with envido.
      if (pendingTruco == CallKind.truco && _canStartEnvido(p)) {
        out.addAll(const [
          Call(CallKind.envido),
          Call(CallKind.realEnvido),
          Call(CallKind.faltaEnvido),
        ]);
      }
      return out;
    }
    for (final c in hands[p]) {
      out.add(PlayCard(c));
    }
    if (_canStartEnvido(p)) {
      out.addAll(const [
        Call(CallKind.envido),
        Call(CallKind.realEnvido),
        Call(CallKind.faltaEnvido),
      ]);
    }
    if (trucoLevel < 4 && (raiseRight == null || raiseRight == p)) {
      out.add(Call(trucoCallForLevel(trucoLevel + 1)));
    }
    out.add(const Fold());
    return out;
  }

  // ---------------------------------------------------------------- actions

  void apply(int p, Action a) {
    final legal = legalActions(p);
    if (!legal.contains(a)) {
      throw IllegalAction('${_name(p)} cannot ${a.label} now');
    }
    switch (a) {
      case NextHand():
        dealer = 1 - dealer;
        _deal();
      case Redeal(:final ask):
        if (ask) {
          log.add(GameEvent(p, 'pide cambio de mano (tres cuatros).'));
          handNumber--; // same hand number, cards dealt again
          _deal();
        } else {
          phase = Phase.playing;
          _scoreFlor();
        }
      case PlayCard(:final card):
        _play(p, card);
      case Call(:final kind):
        _call(p, kind);
      case Respond(:final accept):
        _respond(p, accept);
      case Fold():
        log.add(GameEvent(p, 'se va al mazo.'));
        _endHand(1 - p, trucoLevel, 'la mano (rival al mazo)');
    }
  }

  void _call(int p, CallKind kind) {
    log.add(GameEvent(p, 'canta ${callNames[kind]}.'));
    if (isEnvidoCall(kind)) {
      envidoCalls.add(kind);
      envidoCaller = p;
      return;
    }
    // A raise while answering a truco call accepts the call first.
    if (pendingTruco != null) {
      trucoLevel = trucoLevelOf(pendingTruco!);
    }
    pendingTruco = kind;
    trucoCaller = p;
  }

  int _envidoSum(Iterable<CallKind> calls) => calls.fold(
      0, (s, k) => s + (k == CallKind.envido ? 2 : (k == CallKind.realEnvido ? 3 : 0)));

  void _respond(int p, bool accept) {
    log.add(GameEvent(p, accept ? 'dice quiero.' : 'dice no quiero.'));
    if (envidoPending) {
      envidoDone = true;
      final caller = envidoCaller!;
      if (accept) {
        final points = envidoCalls.last == CallKind.faltaEnvido
            ? faltaValue
            : _envidoSum(envidoCalls);
        final em = envidoOf(dealt[mano]), ed = envidoOf(dealt[dealer]);
        log.add(GameEvent(mano, 'tiene $em de envido.'));
        log.add(GameEvent(dealer, 'tiene $ed de envido.'));
        final w = em >= ed ? mano : dealer;
        _award(w, points, 'el envido');
      } else {
        final points = envidoCalls.length == 1
            ? 1
            : _envidoSum(envidoCalls.take(envidoCalls.length - 1));
        _award(caller, points, 'envido no querido');
      }
      return;
    }
    final caller = trucoCaller!;
    if (accept) {
      trucoLevel = trucoLevelOf(pendingTruco!);
      raiseRight = p;
      pendingTruco = null;
      trucoCaller = null;
    } else {
      pendingTruco = null;
      trucoCaller = null;
      _endHand(caller, trucoLevel, 'truco no querido');
    }
  }

  void _play(int p, Card card) {
    hands[p].remove(card);
    final t = tricks.last;
    t.cards[p] = card;
    log.add(GameEvent(p, 'juega $card.'));
    if (!t.complete) {
      turn = 1 - p;
      return;
    }
    final a = t.cards[0]!.power, b = t.cards[1]!.power;
    t.winner = a == b ? -1 : (a > b ? 0 : 1);
    log.add(GameEvent(t.winner == -1 ? null : t.winner,
        t.winner == -1 ? 'Baza ${tricks.length} parda.' : 'gana la baza ${tricks.length}.'));
    final w = _handWinnerSoFar();
    if (w != null) {
      _endHand(w, trucoLevel, trucoLevel == 1 ? 'la mano' : callNames[trucoCallForLevel(trucoLevel)]!.toLowerCase());
      return;
    }
    final next = t.winner == -1 ? t.leader : t.winner!;
    tricks.add(Trick(next));
    turn = next;
  }

  /// Decides the hand from the completed tricks, following the usual rules:
  /// two tricks win; with a tie ("parda") the earliest decided trick wins;
  /// three ties go to the mano.
  int? _handWinnerSoFar() {
    final done = tricks.where((t) => t.complete).toList();
    final wins = [0, 0];
    for (final t in done) {
      if (t.winner! >= 0) wins[t.winner!]++;
    }
    if (wins[0] >= 2) return 0;
    if (wins[1] >= 2) return 1;
    final anyTie = done.any((t) => t.winner == -1);
    final decided = done.where((t) => t.winner! >= 0).toList();
    if (done.length >= 2 && anyTie && decided.isNotEmpty) return decided.first.winner;
    if (done.length == 3) return decided.isEmpty ? mano : decided.first.winner;
    return null;
  }

  void _endHand(int winner, int points, String reason) {
    handWinner = winner;
    if (phase != Phase.matchOver) phase = Phase.handOver;
    _award(winner, points, reason);
  }

  // ---------------------------------------------------------------- views

  /// Everything player [p] is allowed to see, as JSON. Used by the screen,
  /// by the computer players and sent over the network to a remote player.
  Map<String, Object?> viewFor(int p) {
    final showAll = phase == Phase.handOver || phase == Phase.matchOver;
    return {
      'you': p,
      'rules': rules.toJson(),
      'score': [...score],
      'dealer': dealer,
      'mano': mano,
      'hand': hands[p].map((c) => c.id).toList(),
      'dealt': dealt[p].map((c) => c.id).toList(),
      'oppCards': hands[1 - p].length,
      'oppDealt': showAll ? dealt[1 - p].map((c) => c.id).toList() : null,
      'tricks': tricks.map((t) => t.toJson()).toList(),
      'phase': phase.name,
      'actor': actor,
      'legal': legalActions(p).map((a) => a.toJson()).toList(),
      'envidoCalls': envidoCalls.map((k) => k.name).toList(),
      'envidoCaller': envidoCaller,
      'envidoDone': envidoDone,
      'trucoLevel': trucoLevel,
      'pendingTruco': pendingTruco?.name,
      'trucoCaller': trucoCaller,
      'handNumber': handNumber,
      'handWinner': handWinner,
      'matchWinner': matchWinner,
      'log': log.reversed.take(40).toList().reversed.map((e) => e.toJson()).toList(),
    };
  }
}
