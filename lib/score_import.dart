import 'dart:async';
import 'dart:convert';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' show Text;
import 'package:http/http.dart' as http;
import 'music.dart';

const _limit = 1500000;
const _hosts = {
  'www.cifraclub.com',
  'cifraclub.com',
  'www.cifraclub.com.br',
  'cifraclub.com.br',
};

bool canReadScore(Uri u) =>
    u.scheme == 'https' &&
    u.userInfo.isEmpty &&
    u.port == 443 &&
    _hosts.contains(u.host) &&
    u.pathSegments.where((s) => s.isNotEmpty).length >= 2;

String readTranscription(String text) {
  if (text.length > 60000 ||
      text.trim().isEmpty ||
      text.trim().startsWith('http') ||
      RegExp(r'<(html|script|body)\b', caseSensitive: false).hasMatch(text)) {
    throw const FormatException(
      'Pega solo el texto de la canción con los acordes.',
    );
  }
  final result = normalizeScore(text);
  final matches = RegExp(r'\[([^\]\n]+)\]').allMatches(result);
  if (!matches.any((m) => chordRx.hasMatch(m[1]!))) {
    throw const FormatException(
      'No encontré acordes. Usa una línea de acordes sobre la letra o [G] junto a la sílaba.',
    );
  }
  return result;
}

String scoreFromPage(String source) {
  final doc = html.parse(source);
  for (final block in doc.querySelectorAll('pre')) {
    for (final e in block.querySelectorAll('script,style,button,iframe,svg')) {
      e.remove();
    }
    for (final br in block.querySelectorAll('br')) {
      br.replaceWith(Text('\n'));
    }
    try {
      final score = readTranscription(block.text);
      final lyrics = score.replaceAll(RegExp(r'\[[^\]\n]*\]|\{[^}\n]*\}'), '');
      if (RegExp(r'[a-zA-Záéíóúñ]{2,}').hasMatch(lyrics)) return score;
    } on FormatException {
      continue;
    }
  }
  throw const FormatException(
    'No encontré una transcripción legible en la página.',
  );
}

Future<String> importScore(Uri uri, {http.Client? client}) async {
  if (!canReadScore(uri)) {
    throw const FormatException(
      'Este enlace solo permite completar el título y artista.',
    );
  }
  final transport = client ?? http.Client();
  Future<String> read() async {
    final req = http.Request('GET', uri)..followRedirects = false;
    final response = await transport.send(req);
    if (response.statusCode != 200) {
      throw FormatException(
        'La página no permitió leer la transcripción (HTTP ${response.statusCode}).',
      );
    }
    final bytes = <int>[];
    await for (final part in response.stream) {
      if (bytes.length + part.length > _limit) {
        throw const FormatException(
          'La página supera el tamaño de importación.',
        );
      }
      bytes.addAll(part);
    }
    return scoreFromPage(utf8.decode(bytes, allowMalformed: true));
  }

  try {
    return await read().timeout(const Duration(seconds: 10));
  } on TimeoutException {
    throw const FormatException('La página tardó demasiado en responder.');
  } on http.ClientException {
    throw const FormatException(
      'No se pudo leer la página. Puede deberse a la conexión o a restricciones del sitio.',
    );
  } finally {
    if (client == null) transport.close();
  }
}
