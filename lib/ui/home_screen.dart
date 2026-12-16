/// Start screen: pick a mode and the rule options.
library;

import 'package:material_ui/material_ui.dart';

import '../engine/cards.dart' as tc;
import '../engine/game.dart';
import 'card_widget.dart';
import 'controllers.dart';
import 'online_screen.dart';
import 'rules_screen.dart';
import 'table_screen.dart';

class HomeScreen extends StatefulWidget {
  final String? joinCode;
  const HomeScreen({super.key, this.joinCode});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int target = 30;
  bool flor = true;
  FourFoursRule fourFours = FourFoursRule.cambioDeMano;

  RuleConfig get rules => RuleConfig(target: target, flor: flor, fourFours: fourFours);

  @override
  void initState() {
    super.initState();
    if (widget.joinCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _go(OnlineScreen(rules: rules, joinCode: widget.joinCode)));
    }
  }

  void _go(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: felt,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                PlayingCard(card: tc.Card(1, tc.Suit.espada), width: 70),
                SizedBox(width: 8),
                PlayingCard(card: tc.Card(7, tc.Suit.oro), width: 70),
                SizedBox(width: 8),
                PlayingCard(card: tc.Card(3, tc.Suit.copa), width: 70),
                SizedBox(width: 8),
                PlayingCard(card: tc.Card(12, tc.Suit.basto), width: 70),
              ]),
              const SizedBox(height: 18),
              const Text('Truco chileno',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cream, fontSize: 40, fontWeight: FontWeight.w700)),
              const Text('Para dos jugadores',
                  textAlign: TextAlign.center, style: TextStyle(color: cream, fontSize: 16)),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('vs-computer'),
                onPressed: () => _go(TableScreen(controller: VsComputerController(rules))),
                child: const Text('Contra la computadora'),
              ),
              const SizedBox(height: 10),
              FilledButton.tonal(
                key: const Key('pass-and-play'),
                onPressed: () => _go(TableScreen(controller: PassAndPlayController(rules))),
                child: const Text('Dos jugadores en este dispositivo'),
              ),
              const SizedBox(height: 10),
              FilledButton.tonal(
                key: const Key('online'),
                onPressed: () => _go(OnlineScreen(rules: rules)),
                child: const Text('En línea, navegador a navegador'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => _go(const RulesScreen()),
                child: const Text('Reglas', style: TextStyle(color: cream)),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Opciones', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Row(children: [
                      const Expanded(child: Text('Partida a')),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 15, label: Text('15')),
                          ButtonSegment(value: 30, label: Text('30')),
                        ],
                        selected: {target},
                        onSelectionChanged: (s) => setState(() => target = s.first),
                      ),
                    ]),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Con flor'),
                      value: flor,
                      onChanged: (x) => setState(() => flor = x),
                    ),
                    Row(children: [
                      const Expanded(child: Text('Tres cuatros')),
                      DropdownButton<FourFoursRule>(
                        value: fourFours,
                        onChanged: (x) => setState(() => fourFours = x!),
                        items: const [
                          DropdownMenuItem(value: FourFoursRule.cambioDeMano, child: Text('Cambio de mano')),
                          DropdownMenuItem(value: FourFoursRule.florNegra, child: Text('Flor negra')),
                          DropdownMenuItem(value: FourFoursRule.none, child: Text('Sin regla')),
                        ],
                      ),
                    ]),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
