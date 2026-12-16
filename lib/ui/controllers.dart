/// Connects a game (local or online) to the table screen. Every mode gives
/// the screen a [PlayerView] for the seat being shown and takes moves back.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/actions.dart';
import '../engine/bot.dart';
import '../engine/game.dart';
import '../engine/session.dart';
import '../engine/view.dart';

abstract class GameController extends ChangeNotifier {
  PlayerView? get view;
  void act(Action a);
  String nameOf(int player);
  String get title;

  /// True when [player] is the person holding this device, so messages can
  /// say "Tú cantas" instead of "Jugador 1 canta".
  bool isYou(int player) => false;

  /// Pass and play only: the screen must be covered until the next player
  /// confirms they are holding the device.
  bool get coverScreen => false;
  void uncover() {}

  /// Starts a new match with the same settings (not available online).
  void restart() {}
  bool get canRestart => false;
}

int _newSeed() => DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF;

/// One human (player 0) against the computer (player 1).
class VsComputerController extends GameController {
  final RuleConfig rules;
  final Duration botDelay;
  late TrucoGame game;
  late HeuristicBot bot;
  Timer? _timer;
  final int? fixedSeed;

  VsComputerController(this.rules, {this.botDelay = const Duration(milliseconds: 700), this.fixedSeed}) {
    _start();
  }

  void _start() {
    final seed = fixedSeed ?? _newSeed();
    game = TrucoGame(rules: rules, seed: seed);
    bot = HeuristicBot(seed ^ 0x5bd1e995);
    _scheduleBot();
  }

  @override
  String get title => 'Contra la computadora';

  @override
  PlayerView get view => PlayerView(game.viewFor(0));

  @override
  String nameOf(int p) => p == 0 ? 'Tú' : 'Computadora';

  @override
  bool isYou(int player) => player == 0;

  @override
  void act(Action a) {
    game.apply(0, a);
    notifyListeners();
    _scheduleBot();
  }

  void _scheduleBot() {
    _timer?.cancel();
    if (game.actor != 1) return;
    _timer = Timer(botDelay, () {
      if (game.actor != 1) return;
      game.apply(1, bot.choose(PlayerView(game.viewFor(1))));
      notifyListeners();
      _scheduleBot();
    });
  }

  @override
  bool get canRestart => true;

  @override
  void restart() {
    _timer?.cancel();
    _start();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Two people sharing one device. The screen shows the seat that must act
/// and hides the cards while the device changes hands.
class PassAndPlayController extends GameController {
  final RuleConfig rules;
  late TrucoGame game;
  int _seat = 0;
  bool _cover = false;
  final int? fixedSeed;

  PassAndPlayController(this.rules, {this.fixedSeed}) {
    game = TrucoGame(rules: rules, seed: fixedSeed ?? _newSeed());
    _seat = game.actor ?? 0;
  }

  @override
  String get title => 'Dos jugadores en un dispositivo';

  @override
  PlayerView get view => PlayerView(game.viewFor(_seat));

  @override
  String nameOf(int p) => 'Jugador ${p + 1}';

  int get seat => _seat;

  @override
  bool get coverScreen => _cover;

  @override
  void uncover() {
    _cover = false;
    notifyListeners();
  }

  @override
  void act(Action a) {
    game.apply(_seat, a);
    final next = game.actor;
    if (next != null && next != _seat) {
      _seat = next;
      _cover = true;
    }
    notifyListeners();
  }

  @override
  bool get canRestart => true;

  @override
  void restart() {
    game = TrucoGame(rules: rules, seed: _newSeed());
    _seat = game.actor ?? 0;
    _cover = true;
    notifyListeners();
  }
}

/// Online: this device is the host (player 0) or the guest (player 1).
class OnlineController extends GameController {
  final HostSession? host;
  final GuestSession? guest;
  PlayerView? _view;
  StreamSubscription<PlayerView>? _sub;

  OnlineController.host(HostSession this.host) : guest = null {
    _sub = host!.views.listen(_onView);
    host!.start();
  }

  OnlineController.guest(GuestSession this.guest) : host = null {
    _view = guest!.current;
    _sub = guest!.views.listen(_onView);
  }

  void _onView(PlayerView v) {
    _view = v;
    notifyListeners();
  }

  @override
  String get title => 'En línea (persona a persona)';

  @override
  PlayerView? get view => _view;

  @override
  String nameOf(int p) => isYou(p) ? 'Tú' : 'Rival';

  @override
  bool isYou(int player) => player == (host != null ? 0 : 1);

  @override
  void act(Action a) => host != null ? host!.act(a) : guest!.act(a);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
