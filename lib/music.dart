const keys = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];
const sharp = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
final chordRx = RegExp(
  r'^\(?[A-G][b#]?(?:maj|min|dim|aug|sus|add|m|[0-9()+#b°-])*(?:/[A-G][b#]?)?\)?$',
);
String shift(String chord, int n, {bool sharps = false}) {
  if (n % 12 == 0 || !chordRx.hasMatch(chord)) return chord;
  return chord.replaceAllMapped(RegExp(r'(^\(?|/)([A-G][b#]?)'), (m) {
    final root = m[2]!;
    final index =
        keys.indexOf(root[0]) +
        (root.endsWith('#')
            ? 1
            : root.endsWith('b')
            ? -1
            : 0);
    return '${m[1]}${(sharps ? sharp : keys)[(index + n) % 12]}';
  });
}

// Attach standalone parentheses to the adjacent notes without moving later
// chord anchors. Parentheses in extensions such as G7(b9) stay intact.
List<(int, String)>? chordLine(String line) {
  final notes = <(int, String)>[];
  int? opening;
  for (final m in RegExp(r'\S+').allMatches(line)) {
    var token = m[0]!.replaceAll('♯', '#').replaceAll('♭', 'b');
    if (token == '(' && opening == null) {
      opening = m.start;
      continue;
    }
    if (token == ')' && notes.isNotEmpty && opening == null) {
      final (at, note) = notes.removeLast();
      notes.add((at, '$note)'));
      continue;
    }
    if (opening != null) token = '($token';
    if (!chordRx.hasMatch(token)) return null;
    notes.add((opening ?? m.start, token));
    opening = null;
  }
  return notes.isEmpty || opening != null ? null : notes;
}

const soloLabel =
    r'solo(?:[ \t]+(?:instrumental|de[ \t]+(?:guitarra(?:[ \t]+(?:eléctrica|electrica|acústica|acustica))?|piano|teclado|bajo|bater[ií]a|saxof[oó]n|saxo|viol[ií]n|trompeta|flauta|percusi[oó]n)))?';

String normalizeScore(String raw) {
  final lines = raw
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .replaceAll('\u00a0', ' ')
      .replaceAll('\u200b', '')
      .replaceAll('\t', '    ')
      .split('\n');
  final heading = RegExp(
    r'^\s*\[?(intro(?:ducción)?|coro|estribillo|refrão|pre[- ]?coro|verso|estrofa|puente|interludio|final|primeira parte|segunda parte|'
    '$soloLabel'
    r')(?:\s+\d+)?\]?:?\s*$',
    caseSensitive: false,
  );
  final out = <String>[];
  for (int i = 0; i < lines.length; i++) {
    final line = lines[i].trimRight();
    if (heading.hasMatch(line)) {
      out.add('{${line.replaceAll(RegExp(r'[\[\]:]'), '').trim()}}');
      continue;
    }
    final notes = chordLine(line);
    if (notes == null) {
      out.add(line);
      continue;
    }
    final next = i + 1 < lines.length ? lines[i + 1] : '';
    var lyric = '';
    final group =
        notes.length > 1 &&
        notes.first.$2.startsWith('(') &&
        notes.last.$2.endsWith(')') &&
        !notes.first.$2.endsWith(')');
    if (!group &&
        next.trim().isNotEmpty &&
        chordLine(next) == null &&
        !next.contains('[') &&
        !next.startsWith('{') &&
        !heading.hasMatch(next)) {
      lyric = next;
      i++;
    }
    for (final (at, note) in notes.reversed) {
      lyric = lyric.padRight(at);
      lyric = lyric.replaceRange(at, at, '[$note]');
    }
    out.add(lyric);
  }
  return out.join('\n').trim();
}

Map<String, String> fromLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.host.isEmpty) {
    return {};
  }
  final parts = uri.pathSegments.where((e) => e.isNotEmpty).toList();
  String clean(String v) => v
      .replaceAll(RegExp(r'\.(s?html?|php)$'), '')
      .split(RegExp('[-_]+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
  if (parts.length >= 2 &&
      RegExp(
        r'(^|\.)(cifraclub\.com(\.br)?|lacuerda\.net)$',
      ).hasMatch(uri.host)) {
    return {
      'artist': clean(parts[0]),
      'title': clean(parts[1]),
      'source': text.trim(),
    };
  }
  return {'source': text.trim()};
}

String fold(String v) => v.toLowerCase().replaceAllMapped(
  RegExp('[áéíóúü]'),
  (m) => 'aeiouu'['áéíóúü'.indexOf(m[0]!)],
);
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
const months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];
const days = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];
String pretty(String date) {
  final d = DateTime.parse(date);
  return '${days[d.weekday - 1]} ${d.day} de ${months[d.month - 1]}';
}

String duration(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
List<String> slots(int weekday) => switch (weekday) {
  2 => ['Noche'],
  6 => ['Sábado'],
  7 => ['Mañana', 'Noche'],
  _ => [],
};
