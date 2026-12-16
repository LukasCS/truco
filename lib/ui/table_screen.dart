/// The card table: the rival's cards, the three tricks, your hand, the calls
/// you can make, the score and the game log.
library;

import 'package:material_ui/material_ui.dart' hide Action;

import '../engine/actions.dart';
import '../engine/cards.dart' as tc;
import '../engine/game.dart';
import '../engine/view.dart';
import 'card_widget.dart';
import 'controllers.dart';

const felt = Color(0xFF1F5B3A);
const feltDark = Color(0xFF17452C);
const cream = Color(0xFFF3E9D2);

const _secondPerson = {
  'canta': 'cantas',
  'dice': 'dices',
  'juega': 'juegas',
  'tiene': 'tienes',
  'suma': 'sumas',
  'gana': 'ganas',
  'pide': 'pides',
  'reparte': 'repartes',
};

/// "Computadora canta Truco." or, for the person holding the device,
/// "Tú cantas Truco."
String phrase(GameController c, int player, String text) {
  if (!c.isYou(player)) return '${c.nameOf(player)} $text';
  if (text.startsWith('se va ')) return 'Tú te vas ${text.substring(6)}';
  final i = text.indexOf(' ');
  final verb = i < 0 ? text : text.substring(0, i);
  final rest = i < 0 ? '' : text.substring(i);
  return 'Tú ${_secondPerson[verb] ?? verb}$rest';
}

class TableScreen extends StatelessWidget {
  final GameController controller;
  const TableScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final v = controller.view;
        return Scaffold(
          backgroundColor: felt,
          appBar: AppBar(
            backgroundColor: feltDark,
            foregroundColor: cream,
            title: Text(controller.title),
            actions: [if (v != null) _ScoreChip(view: v, nameOf: controller.nameOf)],
          ),
          body: v == null
              ? const Center(child: Text('Esperando al rival...', style: TextStyle(color: cream)))
              : Stack(children: [
                  _Table(view: v, controller: controller),
                  if (controller.coverScreen) _Cover(controller: controller, view: v),
                ]),
        );
      },
    );
  }
}

class _ScoreChip extends StatelessWidget {
  final PlayerView view;
  final String Function(int) nameOf;
  const _ScoreChip({required this.view, required this.nameOf});

  @override
  Widget build(BuildContext context) {
    final you = view.you, opp = view.opp;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: Text(
          '${nameOf(you)} ${view.score[you]}  -  ${view.score[opp]} ${nameOf(opp)}   (a ${view.rules.target})',
          key: const Key('score'),
          style: const TextStyle(color: cream, fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _Table extends StatelessWidget {
  final PlayerView view;
  final GameController controller;
  const _Table({required this.view, required this.controller});

  String get _status {
    final v = view;
    final name = controller.nameOf;
    switch (v.phase) {
      case Phase.matchOver:
        return phrase(controller, v.matchWinner!, 'gana el partido ${v.score[v.you]} a ${v.score[v.opp]}.');
      case Phase.handOver:
        return phrase(controller, v.handWinner!, 'gana la mano.');
      case Phase.redealOffer:
        return v.yourTurn
            ? 'Tienes tres cuatros: puedes pedir cambio de mano.'
            : 'Esperando a ${name(v.actor!)}.';
      case Phase.playing:
        final call = v.callToAnswer;
        if (call != null) {
          final caller = isEnvidoCall(call) ? v.envidoCaller! : v.trucoCaller!;
          return '${phrase(controller, caller, 'canta ${callNames[call]}.')} ¿Quieres?';
        }
        if (v.yourTurn) return controller.isYou(v.you) ? 'Tu turno.' : 'Tu turno, ${name(v.you)}.';
        return 'Turno de ${name(v.actor!)}.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 900;
      final cardW = (wide ? 96.0 : (box.maxWidth / 5).clamp(56.0, 90.0)).toDouble();
      final main = Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            _OpponentRow(view: view, name: controller.nameOf(view.opp), cardW: cardW * 0.8),
            const SizedBox(height: 8),
            Expanded(child: _Tricks(view: view, cardW: cardW * 0.85, nameOf: controller.nameOf)),
            _StatusBar(text: _status, view: view),
            const SizedBox(height: 8),
            _Hand(view: view, cardW: cardW, onPlay: controller.act),
            const SizedBox(height: 10),
            _Actions(view: view, controller: controller),
          ],
        ),
      );
      if (!wide) return main;
      return Row(children: [
        Expanded(child: main),
        SizedBox(width: 320, child: _LogPanel(view: view, controller: controller)),
      ]);
    });
  }
}

class _OpponentRow extends StatelessWidget {
  final PlayerView view;
  final String name;
  final double cardW;
  const _OpponentRow({required this.view, required this.name, required this.cardW});

  @override
  Widget build(BuildContext context) {
    final shown = view.oppDealt;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(name, style: const TextStyle(color: cream, fontSize: 16)),
        const SizedBox(width: 16),
        if (shown != null)
          for (final c in shown)
            Padding(padding: const EdgeInsets.all(3), child: PlayingCard(card: c, width: cardW * 0.8))
        else
          for (var i = 0; i < view.oppCards; i++)
            Padding(padding: const EdgeInsets.all(3), child: PlayingCard(width: cardW * 0.8)),
      ],
    );
  }
}

class _Tricks extends StatelessWidget {
  final PlayerView view;
  final double cardW;
  final String Function(int) nameOf;
  const _Tricks({required this.view, required this.cardW, required this.nameOf});

  @override
  Widget build(BuildContext context) {
    final tricks = view.tricks;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: _TrickColumn(
                index: i,
                trick: i < tricks.length ? tricks[i] : null,
                view: view,
                cardW: cardW,
                nameOf: nameOf,
              ),
            ),
        ],
      ),
    );
  }
}

class _TrickColumn extends StatelessWidget {
  final int index;
  final TrickView? trick;
  final PlayerView view;
  final double cardW;
  final String Function(int) nameOf;
  const _TrickColumn({required this.index, this.trick, required this.view, required this.cardW, required this.nameOf});

  Widget _slot(tc.Card? c, bool winner) => Container(
        width: cardW + 8,
        height: cardW * 1.5 + 8,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: winner ? const Color(0xFFFFE082) : const Color(0x33F3E9D2), width: winner ? 3 : 1),
        ),
        child: c == null ? null : PlayingCard(card: c, width: cardW),
      );

  @override
  Widget build(BuildContext context) {
    final t = trick;
    String label = 'Baza ${index + 1}';
    if (t?.winner == -1) label += ': parda';
    if (t != null && t.winner != null && t.winner! >= 0) label += ': ${nameOf(t.winner!)}';
    return Column(
      children: [
        _slot(t?.cards[view.opp], t?.winner == view.opp),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: cream, fontSize: 13)),
        const SizedBox(height: 6),
        _slot(t?.cards[view.you], t?.winner == view.you),
      ],
    );
  }
}

class _StatusBar extends StatelessWidget {
  final String text;
  final PlayerView view;
  const _StatusBar({required this.text, required this.view});

  @override
  Widget build(BuildContext context) {
    final env = tc.envidoOf(view.dealt);
    final flor = view.rules.flor && tc.hasFlor(view.dealt);
    final value = switch (view.trucoLevel) { 1 => '1 punto', final n => '$n puntos' };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(color: feltDark, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Expanded(
          child: Text(text,
              key: const Key('status'),
              style: const TextStyle(color: cream, fontSize: 17, fontWeight: FontWeight.w600)),
        ),
        Text('Tu envido: $env${flor ? ' (flor)' : ''}   ·   La mano vale $value',
            style: const TextStyle(color: Color(0xCCF3E9D2), fontSize: 14)),
      ]),
    );
  }
}

class _Hand extends StatelessWidget {
  final PlayerView view;
  final double cardW;
  final void Function(Action) onPlay;
  const _Hand({required this.view, required this.cardW, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final legal = view.legal.whereType<PlayCard>().map((a) => a.card).toSet();
    return SizedBox(
      height: cardW * 1.5 + 12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final c in view.hand)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: PlayingCard(
                key: Key('hand-${c.id}'),
                card: c,
                width: cardW,
                highlight: legal.contains(c),
                onTap: legal.contains(c) ? () => onPlay(PlayCard(c)) : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final PlayerView view;
  final GameController controller;
  const _Actions({required this.view, required this.controller});

  @override
  Widget build(BuildContext context) {
    final buttons = <Widget>[];
    for (final a in view.legal) {
      if (a is PlayCard) continue;
      final danger = a is Fold || (a is Respond && !a.accept);
      buttons.add(FilledButton(
        key: Key('action-${a.label}'),
        style: FilledButton.styleFrom(
          backgroundColor: danger ? const Color(0xFF8C2F39) : const Color(0xFFE0B04E),
          foregroundColor: danger ? cream : const Color(0xFF2B2111),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 16, fontWeight: FontWeight.w700),
        ),
        onPressed: () => controller.act(a),
        child: Text(a.label),
      ));
    }
    if (view.phase == Phase.matchOver && controller.canRestart) {
      buttons.add(FilledButton(
        key: const Key('restart'),
        onPressed: controller.restart,
        child: const Text('Nueva partida'),
      ));
    }
    return SizedBox(
      height: 56,
      child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: buttons),
    );
  }
}

class _LogPanel extends StatelessWidget {
  final PlayerView view;
  final GameController controller;
  const _LogPanel({required this.view, required this.controller});

  @override
  Widget build(BuildContext context) {
    final log = view.log.reversed.toList();
    return Container(
      color: feltDark,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Lo que pasó', style: TextStyle(color: cream, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            itemCount: log.length,
            itemBuilder: (context, i) {
              final e = log[i];
              final line = e.player == null ? e.text : phrase(controller, e.player!, e.text);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(line,
                    style: TextStyle(color: e.player == null ? const Color(0xFFE0B04E) : cream, fontSize: 14)),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _Cover extends StatelessWidget {
  final GameController controller;
  final PlayerView view;
  const _Cover({required this.controller, required this.view});

  @override
  Widget build(BuildContext context) {
    final name = controller.nameOf(view.you);
    return Positioned.fill(
      child: Container(
        color: const Color(0xF0102A1C),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Pasa el dispositivo a $name', style: const TextStyle(color: cream, fontSize: 26)),
          const SizedBox(height: 8),
          const Text('Las cartas quedan tapadas hasta que esté listo.', style: TextStyle(color: cream, fontSize: 16)),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('uncover'),
            onPressed: controller.uncover,
            child: Text('Soy $name, mostrar mis cartas'),
          ),
        ]),
      ),
    );
  }
}
