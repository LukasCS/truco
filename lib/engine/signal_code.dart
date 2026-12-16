/// Turns a WebRTC offer or answer into a short text that players copy and
/// paste (or send as a link), so no signaling server is needed.
library;

import 'dart:convert';

import 'package:archive/archive.dart';

const _prefix = 'TRUCO1:';

String encodeSignal({required String type, required String sdp}) {
  final bytes = utf8.encode(jsonEncode({'t': type, 's': sdp}));
  final packed = const GZipEncoder().encodeBytes(bytes);
  return _prefix + base64Url.encode(packed).replaceAll('=', '');
}

({String type, String sdp}) decodeSignal(String code) {
  var c = code.trim();
  // Accept a full link such as https://.../#join=TRUCO1:...
  final i = c.indexOf(_prefix);
  if (i < 0) throw const FormatException('Este texto no es un código de Truco.');
  c = c.substring(i + _prefix.length).split(RegExp(r'[\s&]')).first;
  while (c.length % 4 != 0) {
    c += '=';
  }
  final bytes = const GZipDecoder().decodeBytes(base64Url.decode(c));
  final m = (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>();
  return (type: m['t'] as String, sdp: m['s'] as String);
}
