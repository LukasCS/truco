import 'dart:convert';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:truco/engine/actions.dart';
import 'package:truco/engine/bot.dart';
import 'package:truco/engine/game.dart';
import 'package:truco/engine/session.dart';
import 'package:truco/engine/signal_code.dart';
import 'package:truco/engine/sim.dart';
import 'package:truco/engine/view.dart';

void main() {
  test('300 computer matches end with no rule-bookkeeping errors', () {
    final r = simulate(
        matches: 300, player0: (s) => HeuristicBot(s), player1: (s) => RandomBot(s), seed: 5);
    expect(r.violations, 0, reason: r.problems.join('\n'));
    expect(r.matches, 300);
    expect(r.wins[0] + r.wins[1], 300);
    expect(r.wins[0], greaterThan(r.wins[1]), reason: 'the heuristic player should beat random moves');
  });

  test('random against random also stays legal, with every rule option', () {
    for (final rules in const [
      RuleConfig(),
      RuleConfig(target: 15, flor: false, fourFours: FourFoursRule.none),
      RuleConfig(fourFours: FourFoursRule.florNegra),
    ]) {
      final r = simulate(
          matches: 100, player0: (s) => RandomBot(s), player1: (s) => RandomBot(s), rules: rules);
      expect(r.violations, 0, reason: r.problems.join('\n'));
    }
  });

  test('online: host and guest play a whole match over a message link', () async {
    final (hostEnd, guestEnd) = MemoryLink.pair();
    final host = HostSession(hostEnd, rules: const RuleConfig(target: 15), seed: 99);
    final guest = GuestSession(guestEnd);
    final hostBot = HeuristicBot(1), guestBot = HeuristicBot(2);
    final done = Completer<void>();

    void step() {
      final hv = host.hostView;
      if (hv.phase == Phase.matchOver) {
        if (!done.isCompleted) done.complete();
        return;
      }
      if (hv.yourTurn || hv.phase == Phase.handOver) {
        scheduleMicrotask(() => host.act(hostBot.choose(host.hostView)));
      }
    }

    host.views.listen((_) => step());
    guest.views.listen((v) {
      if (v.yourTurn) scheduleMicrotask(() => guest.act(guestBot.choose(v)));
    });
    host.start();
    await done.future.timeout(const Duration(seconds: 20));

    expect(host.game.phase, Phase.matchOver);
    expect(host.lastError, isNull);
    expect(guest.current!.phase, Phase.matchOver);
    expect(guest.current!.score, host.game.score);
    // The guest never received the host's cards while a hand was being played.
    for (final raw in hostEnd.sent) {
      if (!raw.contains('"phase":"playing"')) continue;
      final v = PlayerView(((jsonDecodeMap(raw))['view'] as Map).cast());
      expect(v.json['oppDealt'], isNull);
      expect(v.you, 1);
    }
  });

  test('online: an illegal guest move is refused and reported', () async {
    final (hostEnd, guestEnd) = MemoryLink.pair();
    final host = HostSession(hostEnd, rules: const RuleConfig(flor: false), seed: 3);
    final guest = GuestSession(guestEnd);
    host.start();
    await Future<void>.delayed(Duration.zero);
    // Player 0 is mano in the first hand, so a guest move now is out of turn.
    expect(host.game.actor, isNot(1));
    guest.act(const Fold());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(host.lastError, isNotNull);
    expect(guest.lastError, isNotNull);
    expect(host.game.phase, isNot(Phase.handOver));
  });

  test('connection code survives copy and paste and links', () {
    const sdp = 'v=0\r\no=- 4611731400430051336 2 IN IP4 127.0.0.1\r\ns=-\r\nt=0 0\r\n'
        'a=group:BUNDLE 0\r\nm=application 9 UDP/DTLS/SCTP webrtc-datachannel\r\n'
        'c=IN IP4 0.0.0.0\r\na=candidate:1 1 udp 2113937151 192.168.1.20 54400 typ host\r\n';
    final code = encodeSignal(type: 'offer', sdp: sdp);
    expect(code.startsWith('TRUCO1:'), isTrue);
    expect(code.contains(RegExp(r'[\s+/=]')), isFalse, reason: 'safe inside a link');
    final back = decodeSignal('  $code\n');
    expect(back.type, 'offer');
    expect(back.sdp, sdp);
    final fromLink = decodeSignal('https://lukascs.github.io/truco/#join=$code');
    expect(fromLink.sdp, sdp);
    expect(() => decodeSignal('hola'), throwsFormatException);
  });

  test('actions turn into JSON and back', () {
    for (final a in const [
      Fold(),
      NextHand(),
      Respond(true),
      Respond(false),
      Redeal(true),
      Call(CallKind.valeCuatro),
    ]) {
      expect(Action.fromJson(a.toJson()), a);
    }
  });
}

Map<String, Object?> jsonDecodeMap(String raw) =>
    (const JsonDecoder().convert(raw) as Map).cast<String, Object?>();
