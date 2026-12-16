/// The 40-card Spanish deck used for Truco (no 8s and 9s).
library;

enum Suit { espada, basto, oro, copa }

const suitNames = {
  Suit.espada: 'espada',
  Suit.basto: 'basto',
  Suit.oro: 'oro',
  Suit.copa: 'copa',
};

/// One card. [rank] is 1-7, 10, 11 or 12.
class Card {
  final int rank;
  final Suit suit;
  const Card(this.rank, this.suit);

  static const ranks = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12];

  /// Strength in a trick, 14 = strongest (ace of espada), 1 = weakest (4s).
  /// Order: 1 espada, 1 basto, 7 espada, 7 oro, 3s, 2s, 1 oro and 1 copa,
  /// 12s, 11s, 10s, 7 copa and 7 basto, 6s, 5s, 4s.
  int get power {
    if (rank == 1 && suit == Suit.espada) return 14;
    if (rank == 1 && suit == Suit.basto) return 13;
    if (rank == 7 && suit == Suit.espada) return 12;
    if (rank == 7 && suit == Suit.oro) return 11;
    switch (rank) {
      case 3:
        return 10;
      case 2:
        return 9;
      case 1:
        return 8;
      case 12:
        return 7;
      case 11:
        return 6;
      case 10:
        return 5;
      case 7:
        return 4;
      case 6:
        return 3;
      case 5:
        return 2;
      default:
        return 1; // 4s
    }
  }

  /// Value of the card when counting envido or flor: face cards count 0.
  int get envidoValue => rank >= 10 ? 0 : rank;

  String get id => '$rank-${suitNames[suit]}';

  static Card parse(String id) {
    final parts = id.split('-');
    final suit = Suit.values.firstWhere((s) => suitNames[s] == parts[1]);
    return Card(int.parse(parts[0]), suit);
  }

  @override
  bool operator ==(Object other) =>
      other is Card && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => rank * 7 + suit.index;

  @override
  String toString() => '$rank de ${suitNames[suit]}';
}

List<Card> fullDeck() => [
      for (final s in Suit.values)
        for (final r in Card.ranks) Card(r, s),
    ];

/// Small seeded random number generator (xorshift32), so a seed gives the same
/// deal on every platform (Dart VM, web, Android).
class SeededRandom {
  int _state;
  SeededRandom(int seed) : _state = (seed == 0 ? 0x9E3779B9 : seed) & 0xFFFFFFFF;

  int nextUint32() {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _state = x & 0xFFFFFFFF;
    return _state;
  }

  /// Integer in [0, max).
  int nextInt(int max) => nextUint32() % max;

  double nextDouble() => nextUint32() / 4294967296.0;

  int get state => _state;
}

List<Card> shuffledDeck(SeededRandom rng) {
  final deck = fullDeck();
  for (var i = deck.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final t = deck[i];
    deck[i] = deck[j];
    deck[j] = t;
  }
  return deck;
}

/// Envido points of a hand: two cards of one suit score their values plus 20
/// (best pair if all three share a suit); otherwise the highest single value.
int envidoOf(List<Card> hand) {
  var best = 0;
  for (final c in hand) {
    if (c.envidoValue > best) best = c.envidoValue;
  }
  for (var i = 0; i < hand.length; i++) {
    for (var j = i + 1; j < hand.length; j++) {
      if (hand[i].suit == hand[j].suit) {
        final v = 20 + hand[i].envidoValue + hand[j].envidoValue;
        if (v > best) best = v;
      }
    }
  }
  return best;
}

/// True when all three cards share a suit.
bool hasFlor(List<Card> hand) =>
    hand.length == 3 && hand.every((c) => c.suit == hand.first.suit);

/// Flor points: the three values plus 20.
int florOf(List<Card> hand) =>
    20 + hand.fold(0, (sum, c) => sum + c.envidoValue);

/// Three 4s: the worst possible hand.
bool isThreeFours(List<Card> hand) =>
    hand.length == 3 && hand.every((c) => c.rank == 4);
