/// Online play with no server: the host makes an invitation code, the guest
/// pastes it and sends back an answer code, the host pastes that, and the two
/// browsers talk directly over WebRTC.
library;

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../engine/game.dart';
import '../engine/session.dart';
import '../net/webrtc_link.dart';
import 'controllers.dart';
import 'table_screen.dart';

const pagesUrl = 'https://lukascs.github.io/truco/';

enum _Mode { choose, host, guest }

class OnlineScreen extends StatefulWidget {
  final RuleConfig rules;
  final String? joinCode;
  const OnlineScreen({super.key, required this.rules, this.joinCode});

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  _Mode mode = _Mode.choose;
  WebRtcLink? link;
  String? myCode;
  String? error;
  bool busy = false;
  final pasteBox = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.joinCode != null) {
      mode = _Mode.guest;
      pasteBox.text = widget.joinCode!;
    }
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await job();
    } catch (e) {
      error = e is FormatException ? e.message : 'No se pudo conectar: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  void _openTable(GameController c) {
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => TableScreen(controller: c)));
  }

  Future<void> _startHost() => _run(() async {
        mode = _Mode.host;
        final l = WebRtcLink();
        link = l;
        myCode = await l.createOffer();
        l.opened.then((_) {
          final host = HostSession(l, rules: widget.rules, seed: Random().nextInt(1 << 31));
          if (mounted) _openTable(OnlineController.host(host));
        });
      });

  Future<void> _hostConnect() => _run(() => link!.acceptAnswer(pasteBox.text));

  Future<void> _guestAnswer() => _run(() async {
        final l = WebRtcLink();
        link = l;
        myCode = await l.answerOffer(pasteBox.text);
        // Listen before the channel opens so the first message is not missed.
        final guest = GuestSession(l);
        l.opened.then((_) {
          if (mounted) _openTable(OnlineController.guest(guest));
        });
      });

  Widget _codeBox(String code, {bool withLink = false}) {
    final linkText = '$pagesUrl#join=$code';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(10),
        height: 90,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
        child: SingleChildScrollView(child: SelectableText(code, key: const Key('my-code'))),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          onPressed: () => Clipboard.setData(ClipboardData(text: code)),
          label: const Text('Copiar código'),
        ),
        if (withLink)
          OutlinedButton.icon(
            icon: const Icon(Icons.link),
            onPressed: () => Clipboard.setData(ClipboardData(text: linkText)),
            label: const Text('Copiar enlace'),
          ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final steps = <Widget>[];
    switch (mode) {
      case _Mode.choose:
        steps.addAll([
          const Text('Juega con otra persona, cada uno en su navegador. No hay servidor: '
              'se intercambian dos códigos (por WhatsApp, correo o como quieran) y los navegadores se conectan directo.'),
          const SizedBox(height: 16),
          FilledButton(key: const Key('host'), onPressed: busy ? null : _startHost, child: const Text('Crear partida')),
          const SizedBox(height: 8),
          OutlinedButton(
              key: const Key('guest'),
              onPressed: () => setState(() => mode = _Mode.guest),
              child: const Text('Tengo un código de invitación')),
        ]);
      case _Mode.host:
        steps.addAll([
          const Text('1. Envía este código (o el enlace) a tu rival.'),
          const SizedBox(height: 8),
          if (myCode == null) const LinearProgressIndicator() else _codeBox(myCode!, withLink: true),
          const SizedBox(height: 16),
          const Text('2. Pega aquí el código de respuesta que te devuelva.'),
          TextField(controller: pasteBox, maxLines: 3, decoration: const InputDecoration(hintText: 'TRUCO1:...')),
          const SizedBox(height: 8),
          FilledButton(onPressed: busy || myCode == null ? null : _hostConnect, child: const Text('Conectar')),
          const SizedBox(height: 8),
          const Text('La partida empieza sola cuando los dos navegadores se conectan.'),
        ]);
      case _Mode.guest:
        steps.addAll([
          const Text('1. Pega el código de invitación (o abre el enlace que te enviaron).'),
          TextField(controller: pasteBox, maxLines: 3, decoration: const InputDecoration(hintText: 'TRUCO1:...')),
          const SizedBox(height: 8),
          FilledButton(onPressed: busy || myCode != null ? null : _guestAnswer, child: const Text('Crear respuesta')),
          if (myCode != null) ...[
            const SizedBox(height: 16),
            const Text('2. Devuelve este código de respuesta al anfitrión.'),
            const SizedBox(height: 8),
            _codeBox(myCode!),
            const SizedBox(height: 8),
            const Text('Esperando que el anfitrión pegue tu respuesta...'),
          ],
        ]);
    }
    if (error != null) {
      steps.addAll([const SizedBox(height: 12), Text(error!, style: const TextStyle(color: Color(0xFFB00020)))]);
    }
    if (busy) steps.addAll([const SizedBox(height: 12), const LinearProgressIndicator()]);
    return Scaffold(
      appBar: AppBar(title: const Text('Jugar en línea')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.all(20), children: steps),
        ),
      ),
    );
  }

  @override
  void dispose() {
    pasteBox.dispose();
    super.dispose();
  }
}
