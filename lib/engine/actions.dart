/// Moves a player can make. Every action can be turned into JSON and back,
/// so the same moves travel over a peer-to-peer data channel.
library;

import 'cards.dart';

enum CallKind { envido, realEnvido, faltaEnvido, truco, retruco, valeCuatro }

const callNames = {
  CallKind.envido: 'Envido',
  CallKind.realEnvido: 'Real envido',
  CallKind.faltaEnvido: 'Falta envido',
  CallKind.truco: 'Truco',
  CallKind.retruco: 'Retruco',
  CallKind.valeCuatro: 'Vale cuatro',
};

bool isEnvidoCall(CallKind k) =>
    k == CallKind.envido || k == CallKind.realEnvido || k == CallKind.faltaEnvido;

/// Accepted value of a truco-ladder call.
int trucoLevelOf(CallKind k) => switch (k) {
      CallKind.truco => 2,
      CallKind.retruco => 3,
      CallKind.valeCuatro => 4,
      _ => throw ArgumentError('$k is not a truco call'),
    };

CallKind trucoCallForLevel(int level) => switch (level) {
      2 => CallKind.truco,
      3 => CallKind.retruco,
      4 => CallKind.valeCuatro,
      _ => throw ArgumentError('no truco call for level $level'),
    };

sealed class Action {
  const Action();
  Map<String, Object?> toJson();

  static Action fromJson(Map<String, Object?> j) {
    switch (j['t']) {
      case 'play':
        return PlayCard(Card.parse(j['card'] as String));
      case 'call':
        return Call(CallKind.values.byName(j['k'] as String));
      case 'resp':
        return Respond(j['a'] as bool);
      case 'fold':
        return const Fold();
      case 'redeal':
        return Redeal(j['a'] as bool);
      case 'next':
        return const NextHand();
    }
    throw FormatException('unknown action ${j['t']}');
  }

  String get label;
}

class PlayCard extends Action {
  final Card card;
  const PlayCard(this.card);
  @override
  Map<String, Object?> toJson() => {'t': 'play', 'card': card.id};
  @override
  String get label => 'Jugar $card';
  @override
  bool operator ==(Object other) => other is PlayCard && other.card == card;
  @override
  int get hashCode => card.hashCode;
}

class Call extends Action {
  final CallKind kind;
  const Call(this.kind);
  @override
  Map<String, Object?> toJson() => {'t': 'call', 'k': kind.name};
  @override
  String get label => callNames[kind]!;
  @override
  bool operator ==(Object other) => other is Call && other.kind == kind;
  @override
  int get hashCode => 100 + kind.index;
}

/// Answer to a pending call: true = "Quiero", false = "No quiero".
class Respond extends Action {
  final bool accept;
  const Respond(this.accept);
  @override
  Map<String, Object?> toJson() => {'t': 'resp', 'a': accept};
  @override
  String get label => accept ? 'Quiero' : 'No quiero';
  @override
  bool operator ==(Object other) => other is Respond && other.accept == accept;
  @override
  int get hashCode => accept ? 201 : 200;
}

/// "Me voy al mazo": give up the hand.
class Fold extends Action {
  const Fold();
  @override
  Map<String, Object?> toJson() => {'t': 'fold'};
  @override
  String get label => 'Irse al mazo';
  @override
  bool operator ==(Object other) => other is Fold;
  @override
  int get hashCode => 300;
}

/// Answer to the "cambio de mano" offer when holding three 4s.
class Redeal extends Action {
  final bool ask;
  const Redeal(this.ask);
  @override
  Map<String, Object?> toJson() => {'t': 'redeal', 'a': ask};
  @override
  String get label => ask ? 'Pedir cambio de mano' : 'Jugar con estas cartas';
  @override
  bool operator ==(Object other) => other is Redeal && other.ask == ask;
  @override
  int get hashCode => ask ? 401 : 400;
}

class NextHand extends Action {
  const NextHand();
  @override
  Map<String, Object?> toJson() => {'t': 'next'};
  @override
  String get label => 'Siguiente mano';
  @override
  bool operator ==(Object other) => other is NextHand;
  @override
  int get hashCode => 500;
}
