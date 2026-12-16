/// Online play between two devices with no game server. The host keeps the
/// only copy of the game and sends the guest just the guest's view; the
/// guest sends back its moves. Messages are small JSON strings, so any
/// two-way text channel works: a WebRTC data channel in the app, or an
/// in-memory pipe in the tests.
library;

import 'dart:async';
import 'dart:convert';

import 'actions.dart';
import 'game.dart';
import 'view.dart';

/// A two-way text channel.
abstract class MessageLink {
  void send(String message);
  Stream<String> get messages;
  void close();
}

/// Two linked in-memory ends, for tests and for local play.
class MemoryLink implements MessageLink {
  final _in = StreamController<String>();
  late MemoryLink _other;
  final List<String> sent = [];

  static (MemoryLink, MemoryLink) pair() {
    final a = MemoryLink(), b = MemoryLink();
    a._other = b;
    b._other = a;
    return (a, b);
  }

  @override
  void send(String message) {
    sent.add(message);
    _other._in.add(message);
  }

  @override
  Stream<String> get messages => _in.stream;

  @override
  void close() => _in.close();
}

const protocolVersion = 1;

/// Runs on the device that created the offer. Player 0 is the host.
class HostSession {
  final TrucoGame game;
  final MessageLink link;
  final _views = StreamController<PlayerView>.broadcast();
  late final StreamSubscription<String> _sub;
  String? lastError;

  HostSession(this.link, {RuleConfig rules = const RuleConfig(), required int seed})
      : game = TrucoGame(rules: rules, seed: seed) {
    _sub = link.messages.listen(_onMessage);
  }

  Stream<PlayerView> get views => _views.stream;
  PlayerView get hostView => PlayerView(game.viewFor(0));

  void start() {
    link.send(jsonEncode({'type': 'hello', 'v': protocolVersion}));
    _publish();
  }

  /// A move by the host player (player 0).
  void act(Action a) {
    game.apply(0, a);
    _publish();
  }

  void _onMessage(String raw) {
    final m = (jsonDecode(raw) as Map).cast<String, Object?>();
    if (m['type'] != 'action') return;
    try {
      game.apply(1, Action.fromJson((m['action'] as Map).cast()));
      _publish();
    } on IllegalAction catch (e) {
      lastError = e.message;
      link.send(jsonEncode({'type': 'error', 'message': e.message}));
      _publish();
    }
  }

  void _publish() {
    link.send(jsonEncode({'type': 'view', 'view': game.viewFor(1)}));
    _views.add(hostView);
  }

  Future<void> close() async {
    await _sub.cancel();
    await _views.close();
  }
}

/// Runs on the device that pasted the offer. The guest is player 1.
class GuestSession {
  final MessageLink link;
  final _views = StreamController<PlayerView>.broadcast();
  late final StreamSubscription<String> _sub;
  PlayerView? current;
  String? lastError;

  GuestSession(this.link) {
    _sub = link.messages.listen(_onMessage);
  }

  Stream<PlayerView> get views => _views.stream;

  void act(Action a) {
    link.send(jsonEncode({'type': 'action', 'action': a.toJson()}));
  }

  void _onMessage(String raw) {
    final m = (jsonDecode(raw) as Map).cast<String, Object?>();
    switch (m['type']) {
      case 'view':
        current = PlayerView((m['view'] as Map).cast());
        _views.add(current!);
      case 'error':
        lastError = m['message'] as String;
    }
  }

  Future<void> close() async {
    await _sub.cancel();
    await _views.close();
  }
}
