/// The rules, in short, as the game plays them.
library;

import 'package:material_ui/material_ui.dart';

const rulesText = '''
Truco chileno se juega con la baraja española de 40 cartas (sin 8 ni 9). En el sur de Chile, sobre todo en la Patagonia y Chiloé, se juega como el truco argentino y casi siempre con flor.

Orden de las cartas, de mayor a menor: as de espada, as de basto, 7 de espada, 7 de oro, los 3, los 2, as de oro y as de copa, los 12, los 11, los 10, 7 de copa y 7 de basto, los 6, los 5 y los 4.

Cada mano se reparten 3 cartas. Gana la mano quien gana 2 de las 3 bazas. Si una baza queda parda (empate), decide la primera baza que no fue parda; si las tres son pardas, gana el mano (el que juega primero).

Truco: la mano vale 1 punto. Con "Truco" pasa a 2, con "Retruco" a 3 y con "Vale cuatro" a 4. Solo puede subir quien aceptó la última apuesta. Si no se quiere, el que cantó gana lo que valía antes (1, 2 o 3).

Envido: se canta en la primera baza, antes de jugar tu carta. Dos cartas del mismo palo suman 20 más su valor (las figuras valen 0); si no, vale la carta más alta. Envido vale 2, Real envido 3 y Falta envido lo que le falta al que va ganando para llegar a la meta. Si no se quiere, el que cantó gana 1 punto (o lo ya aceptado). Empate: gana el mano. "El envido va primero": al primer Truco se puede responder con Envido.

Flor: tres cartas del mismo palo dan 3 puntos y no hay envido en esa mano. Si los dos tienen flor, la flor mayor gana 6.

Tres cuatros: según lo que elijas, se puede pedir "cambio de mano" (se reparte de nuevo) o se cuentan como "flor negra" (3 puntos).

Irse al mazo: abandonas la mano y el rival gana lo que vale la mano en ese momento.

Gana el partido quien llega primero a 30 puntos (15 en partida corta).

Fuentes: pagat.com/put/truco_ar.html (reglas del truco argentino) y el artículo "Truco (juego de naipes)" de Wikipedia en español (sección sobre Chile).
''';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reglas')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            for (final p in rulesText.trim().split('\n\n'))
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(p, style: const TextStyle(fontSize: 16, height: 1.4))),
          ]),
        ),
      ),
    );
  }
}
