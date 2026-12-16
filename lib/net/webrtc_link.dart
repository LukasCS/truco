/// A peer-to-peer connection between two browsers (or phones) using a WebRTC
/// data channel. The offer and the answer are exchanged by copy and paste
/// (see signal_code.dart), so there is no signaling server.
///
/// A public STUN server (stun.l.google.com) is used only to discover each
/// device's public address; it never sees the game. Players on the same
/// network connect without it. Some strict networks block direct
/// connections; a TURN relay would fix that but is not part of this project.
library;

import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../engine/session.dart';
import '../engine/signal_code.dart';

const _config = {
  'iceServers': [
    {'urls': 'stun:stun.l.google.com:19302'},
  ],
};

class WebRtcLink implements MessageLink {
  RTCPeerConnection? _pc;
  RTCDataChannel? _channel;
  final _incoming = StreamController<String>.broadcast();
  final _open = Completer<void>();

  /// Completes when the data channel is open and the game can start.
  Future<void> get opened => _open.future;

  @override
  Stream<String> get messages => _incoming.stream;

  @override
  void send(String message) => _channel?.send(RTCDataChannelMessage(message));

  void _useChannel(RTCDataChannel ch) {
    _channel = ch;
    ch.onMessage = (m) => _incoming.add(m.text);
    ch.onDataChannelState = (s) {
      if (s == RTCDataChannelState.RTCDataChannelOpen && !_open.isCompleted) {
        _open.complete();
      }
    };
  }

  Future<String> _localCodeWhenGathered(String type) async {
    final pc = _pc!;
    final gathered = Completer<void>();
    pc.onIceGatheringState = (s) {
      if (s == RTCIceGatheringState.RTCIceGatheringStateComplete && !gathered.isCompleted) {
        gathered.complete();
      }
    };
    if (await pc.getIceGatheringState() == RTCIceGatheringState.RTCIceGatheringStateComplete) {
      gathered.complete();
    }
    // All candidates go inside the code, so wait for gathering (at most 4 s).
    await gathered.future.timeout(const Duration(seconds: 4), onTimeout: () {});
    final desc = await pc.getLocalDescription();
    return encodeSignal(type: type, sdp: desc!.sdp!);
  }

  /// Host step 1: make the offer code to send to the other player.
  Future<String> createOffer() async {
    _pc = await createPeerConnection(_config);
    _useChannel(await _pc!.createDataChannel('truco', RTCDataChannelInit()..ordered = true));
    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    return _localCodeWhenGathered('offer');
  }

  /// Host step 2: paste the answer code that came back.
  Future<void> acceptAnswer(String code) async {
    final s = decodeSignal(code);
    if (s.type != 'answer') throw const FormatException('Ese código es una invitación, no una respuesta.');
    await _pc!.setRemoteDescription(RTCSessionDescription(s.sdp, 'answer'));
  }

  /// Guest: paste the offer code and get the answer code to send back.
  Future<String> answerOffer(String code) async {
    final s = decodeSignal(code);
    if (s.type != 'offer') throw const FormatException('Ese código es una respuesta, no una invitación.');
    _pc = await createPeerConnection(_config);
    _pc!.onDataChannel = _useChannel;
    await _pc!.setRemoteDescription(RTCSessionDescription(s.sdp, 'offer'));
    final answer = await _pc!.createAnswer();
    await _pc!.setLocalDescription(answer);
    return _localCodeWhenGathered('answer');
  }

  @override
  void close() {
    _channel?.close();
    _pc?.close();
    _incoming.close();
  }
}
