/// A read-only picture of the game from one player's seat, built from the
/// JSON that [TrucoGame.viewFor] produces. Screens and computer players use
/// only this, so they never see the other player's hidden cards.
library;

import 'actions.dart';
import 'cards.dart';
import 'game.dart';

class TrickView {
  final int leader;
  final List<Card?> cards;
  final int? winner;
  TrickView(this.leader, this.cards, this.winner);
}

class PlayerView {
  final Map<String, Object?> json;
  PlayerView(this.json);

  int get you => json['you'] as int;
  int get opp => 1 - you;
  RuleConfig get rules => RuleConfig.fromJson((json['rules'] as Map).cast());
  List<int> get score => (json['score'] as List).cast<int>();
  int get dealer => json['dealer'] as int;
  int get mano => json['mano'] as int;
  List<Card> get hand => _cards(json['hand']);
  List<Card> get dealt => _cards(json['dealt']);
  int get oppCards => json['oppCards'] as int;
  List<Card>? get oppDealt => json['oppDealt'] == null ? null : _cards(json['oppDealt']);
  Phase get phase => Phase.values.byName(json['phase'] as String);
  int? get actor => json['actor'] as int?;
  bool get yourTurn => actor == you;
  List<Action> get legal => (json['legal'] as List)
      .map((a) => Action.fromJson((a as Map).cast()))
      .toList();
  List<CallKind> get envidoCalls =>
      (json['envidoCalls'] as List).map((k) => CallKind.values.byName(k as String)).toList();
  int? get envidoCaller => json['envidoCaller'] as int?;
  bool get envidoDone => json['envidoDone'] as bool;
  int get trucoLevel => json['trucoLevel'] as int;
  CallKind? get pendingTruco =>
      json['pendingTruco'] == null ? null : CallKind.values.byName(json['pendingTruco'] as String);
  int? get trucoCaller => json['trucoCaller'] as int?;
  int get handNumber => json['handNumber'] as int;
  int? get handWinner => json['handWinner'] as int?;
  int? get matchWinner => json['matchWinner'] as int?;
  List<GameEvent> get log =>
      (json['log'] as List).map((e) => GameEvent.fromJson((e as Map).cast())).toList();

  List<TrickView> get tricks => (json['tricks'] as List).map((t) {
        final m = (t as Map).cast<String, Object?>();
        final cs = (m['cards'] as List).map((c) => c == null ? null : Card.parse(c as String)).toList();
        return TrickView(m['lead'] as int, cs, m['winner'] as int?);
      }).toList();

  /// The call this player must answer now, if any.
  CallKind? get callToAnswer {
    if (!yourTurn) return null;
    final ec = envidoCalls;
    if (ec.isNotEmpty && !envidoDone) return ec.last;
    return pendingTruco;
  }

  static List<Card> _cards(Object? list) =>
      (list as List).map((c) => Card.parse(c as String)).toList();
}
