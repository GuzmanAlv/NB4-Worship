part of 'main.dart';

// Only annotate the text. Never replace, number or merge the author's lines.
final _structureHighlights = RegExp(
  r'\b(?:introducci[oó]n|intro|verso|estrofa|pre[ -]?coro|post[ -]?coro|coro|estribillo|interludio|instrumental|coda|outro|refr[aá]n|vamp|verse|chorus|bridge)(?:[ \t]*\d+)?\b|/+',
  caseSensitive: false,
);
final _standaloneLabel = RegExp(
  r'^[ \t/]*[\[({]?[ \t]*((?:puente|final|'
  '$soloLabel'
  r')(?:[ \t]*\d+)?)[ \t]*[\])}]?[ \t]*:?[ \t]*(?:[x×][ \t]*\d+)?[ \t/]*$',
  caseSensitive: false,
);
Iterable<({int start, String text})> structureLabels(String raw) sync* {
  for (final line in RegExp(r'[^\r\n]+').allMatches(raw)) {
    final text = line[0]!;
    final standalone = _standaloneLabel.firstMatch(text)?[1];
    if (standalone != null) {
      final at = text.indexOf(standalone);
      yield* _structureHighlights
          .allMatches(text.substring(0, at))
          .map((m) => (start: line.start + m.start, text: m[0]!));
      yield (start: line.start + at, text: standalone);
      for (final m in _structureHighlights.allMatches(
        text,
        at + standalone.length,
      )) {
        yield (start: line.start + m.start, text: m[0]!);
      }
    } else {
      for (final m in _structureHighlights.allMatches(text)) {
        yield (start: line.start + m.start, text: m[0]!);
      }
    }
  }
}

String sectionKey(String label) =>
    fold(label).replaceAll(RegExp(r'[ \t-]'), '');

const _shades = {
  'Verde': (green, Color(0xff006849)),
  'Azul': (Color(0xff81caff), Color(0xff005da6)),
  'Violeta': (Color(0xffc5a1ff), Color(0xff6d32b0)),
  'Ámbar': (Color(0xffffc465), Color(0xff905100)),
  'Rosa': (Color(0xffff9cbe), Color(0xffa81b59)),
};

Color sectionColor(BuildContext c, Object? shade) {
  final pair = _shades[shade] ?? _shades['Verde']!;
  return Theme.of(c).brightness == Brightness.dark ? pair.$1 : pair.$2;
}

TextSpan structureText(
  BuildContext c,
  String raw,
  Map colors,
  TextStyle? style,
) {
  final spans = <TextSpan>[];
  var start = 0;
  for (final m in structureLabels(raw)) {
    if (m.start > start) {
      spans.add(TextSpan(text: raw.substring(start, m.start)));
    }
    final label = m.text;
    spans.add(
      TextSpan(
        text: label,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: sectionColor(
            c,
            label.startsWith('/') ? 'Verde' : colors[sectionKey(label)],
          ),
        ),
      ),
    );
    start = m.start + label.length;
  }
  spans.add(TextSpan(text: raw.substring(start)));
  return TextSpan(style: style, children: spans);
}

class StructureController extends TextEditingController {
  StructureController(RowData r)
    : colors = Map<String, dynamic>.from(r['structureColors'] ?? {}),
      super(text: r['structure'] ?? '');
  final Map<String, dynamic> colors;
  void paintLabel(String label, String shade) {
    colors[sectionKey(label)] = shade;
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: true,
      );
    }
    return structureText(context, text, colors, style);
  }
}

Widget structureEditor(StructureController ctl) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    TextField(
      controller: ctl,
      minLines: 6,
      maxLines: null,
      style: const TextStyle(height: 1.5),
      decoration: const InputDecoration(
        alignLabelWithHint: true,
        labelText: 'Estructura de la canción',
        hintText:
            'Intro\nVerso 1\nEntra la voz principal\nPrecoro\nCoro ×2\nPuente',
      ),
    ),
    ValueListenableBuilder<TextEditingValue>(
      valueListenable: ctl,
      builder: (c, value, _) {
        final labels = <String, String>{};
        for (final match in structureLabels(value.text)) {
          final name = match.text;
          if (name.startsWith('/')) continue;
          labels.putIfAbsent(sectionKey(name), () => name);
        }
        if (labels.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              for (final entry in labels.entries)
                ActionChip(
                  avatar: Icon(
                    Icons.palette_outlined,
                    color: sectionColor(c, ctl.colors[entry.key]),
                    size: 18,
                  ),
                  label: Text(entry.value),
                  onPressed: () async {
                    final choice = await showModalBottomSheet<String>(
                      context: c,
                      showDragHandle: true,
                      useSafeArea: true,
                      builder: (sheet) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            ListTile(
                              title: title('Color de ${entry.value}', 19),
                            ),
                            for (final shade in _shades.keys)
                              ListTile(
                                leading: Icon(
                                  Icons.circle,
                                  color: sectionColor(sheet, shade),
                                ),
                                title: Text(shade),
                                trailing:
                                    (ctl.colors[entry.key] ?? 'Verde') == shade
                                    ? const Icon(Icons.check)
                                    : null,
                                onTap: () => Navigator.pop(sheet, shade),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (choice != null && c.mounted) {
                      ctl.paintLabel(entry.value, choice);
                    }
                  },
                ),
            ],
          ),
        );
      },
    ),
    gap(),
  ],
);

Widget songStructure(BuildContext c, RowData r, double size) {
  final String raw = r['structure'] ?? '';
  if (raw.trim().isEmpty) {
    return box(
      c,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Esta canción aún no tiene estructura.'),
          if (db.admin)
            TextButton.icon(
              onPressed: () => editSong(r),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar canción'),
            ),
        ],
      ),
    );
  }
  return Text.rich(
    structureText(
      c,
      raw,
      r['structureColors'] ?? {},
      Theme.of(c).textTheme.bodyLarge!.copyWith(
        fontSize: size,
        height: 1.55,
        decoration: TextDecoration.none,
      ),
    ),
  );
}
