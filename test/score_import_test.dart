import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nb4_worship/music.dart';
import 'package:nb4_worship/score_import.dart';

void main() {
  final url = Uri.parse(
    'https://www.cifraclub.com/gerry-marquez/eres-digno-de-gloria/',
  );
  test('URL del formulario y HTML legible', () async {
    expect(fromLink(url.toString())['title'], 'Eres Digno De Gloria');
    expect(fromLink(url.toString())['artist'], 'Gerry Marquez');
    final client = MockClient(
      (r) async => http.Response.bytes(
        utf8.encode(
          '<pre>[Coro]<br><b>G</b>    <b>D/F#</b><br>Canto aquí</pre>',
        ),
        200,
      ),
    );
    expect(
      await importScore(url, client: client),
      '{Coro}\n[G]Canto[D/F#] aquí',
    );
  });
  test('Rechazo HTTP o página sin transcripción', () async {
    for (final code in [403, 200]) {
      final c = MockClient(
        (r) async => http.Response('<pre>Sin partitura</pre>', code),
      );
      await expectLater(importScore(url, client: c), throwsFormatException);
    }
    expect(
      canReadScore(Uri.parse('https://www.cifraclub.com.otro.test/x/y')),
      isFalse,
    );
  });
  test('Pegar acordes, cambios de línea y espacios', () {
    const clean = '{Verso 1}\n[F#m7]Mi [Bb]voz';
    expect(
      readTranscription('[Verso 1]\r\nF♯m7\u00a0B♭\r\nCanto hoy'),
      '{Verso 1}\n[F#m7]Canto[Bb] hoy',
    );
    expect(normalizeScore(clean), clean);
    expect(() => readTranscription(url.toString()), throwsFormatException);
  });
}
