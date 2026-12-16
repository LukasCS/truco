import 'package:material_ui/material_ui.dart';

import 'ui/home_screen.dart';

/// An invitation link looks like https://lukascs.github.io/truco/#join=TRUCO1:...
String? joinCodeFromUrl(Uri url) {
  final f = url.fragment;
  if (!f.startsWith('join=')) return null;
  return Uri.decodeComponent(f.substring(5));
}

void main() {
  runApp(TrucoApp(joinCode: joinCodeFromUrl(Uri.base)));
}

class TrucoApp extends StatelessWidget {
  final String? joinCode;
  const TrucoApp({super.key, this.joinCode});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Truco chileno',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1F5B3A),
        fontFamily: 'Roboto',
      ),
      home: HomeScreen(joinCode: joinCode),
    );
  }
}
