part of 'main.dart';

List<({String name, int times})> structureSteps(String raw) {
  final steps = <({String name, int times})>[];
  final repeat = RegExp(r'^(.+?)\s*[x×]\s*([1-9]\d*)$', caseSensitive: false);
  for (final line in const LineSplitter().convert(raw)) {
    final text = line.trim();
    if (text.isEmpty) continue;
    final m = repeat.firstMatch(text);
    final times = int.tryParse(m?[2] ?? '');
    final name = times == null ? text : m![1]!.trim();
    if (steps.isNotEmpty && fold(steps.last.name) == fold(name)) {
      final prev = steps.removeLast();
      steps.add((name: prev.name, times: prev.times + (times ?? 1)));
    } else {
      steps.add((name: name, times: times ?? 1));
    }
  }
  return steps;
}

Widget structureEditor(TextEditingController ctl) {
  void append(String part) {
    final before = ctl.text.trimRight();
    final text = before.isEmpty ? part : '$before\n$part';
    ctl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final part in [
            'Intro',
            'Estrofa',
            'Pre-coro',
            'Coro',
            'Puente',
            'Instrumental',
            'Final',
          ])
            ActionChip(label: Text(part), onPressed: () => append(part)),
        ],
      ),
      gap(10),
      input('Orden de la canción', ctl, lines: 4),
    ],
  );
}

Widget songStructure(BuildContext c, RowData r, double size) {
  final steps = structureSteps(r['structure'] ?? '');
  if (steps.isEmpty) {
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
  return Column(
    children: [
      for (final (i, step) in steps.indexed) ...[
        box(
          c,
          Row(
            children: [
              Text(
                (i + 1).toString().padLeft(2, '0'),
                style: TextStyle(color: accent(c), fontWeight: FontWeight.bold),
              ),
              gap(14),
              Expanded(
                child: Text(
                  step.name,
                  style: TextStyle(fontSize: size, fontWeight: FontWeight.w600),
                ),
              ),
              if (step.times > 1) ...[
                gap(8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accent(c).withValues(alpha: .13),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '×${step.times}',
                    semanticsLabel: '${step.times} veces',
                    style: TextStyle(
                      color: accent(c),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          padding: 14,
        ),
        gap(8),
      ],
    ],
  );
}
