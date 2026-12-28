import 'package:nb4_worship/main.dart';
import 'package:nb4_worship/music.dart';

List<RowData> sample() {
  final sat = now.add(Duration(days: (6 - now.weekday) % 7));
  final d = dayKey(sat);
  final songs = <RowData>[];
  const names = [
    'Un canto nuevo',
    'En tu presencia',
    'Luz del amanecer',
    'Nuestra esperanza',
    'Siempre fiel',
    'Una sola voz',
  ];
  const verses = [
    'Hoy levantamos nuestra voz|con alegría y gratitud',
    'En el silencio de este hogar|tu paz nos vuelve a reunir',
    'La noche ya se terminó|el cielo vuelve a florecer',
    'En medio de la tempestad|tu mano nos sostendrá',
    'Desde el inicio hasta el final|tu amor nos acompaña',
    'Distintos son nuestros caminos|un mismo canto nos unió',
  ];
  for (int i = 0; i < names.length; i++) {
    final v = verses[i].split('|');
    final n = [7, 2, 0, 5, 9, 3][i];
    final a = keys[n],
        b = keys[(n + 5) % 12],
        e = keys[(n + 7) % 12],
        m = '${keys[(n + 9) % 12]}m';
    songs.add({
      'id': 's$i',
      'kind': 'song',
      'title': names[i],
      'artist': 'NB4 · Ejemplo',
      'key': a,
      'bpm': [112, 72, 94, 68, 78, 104][i],
      'meter': '4/4',
      'seconds': [225, 264, 201, 277, 245, 213][i],
      'state': states[i < 4 ? 0 : i - 3],
      'category': i.isEven ? 'Alabanza' : 'Adoración',
      'score':
          '{Intro}\n[$a]    [$b]    [$m]    [$e]\n\n{Verso 1}\n[$a]${v[0]}\n[$b]${v[1]}\n[$m]Venimos juntos a [$e]cantar\n[$b]con todo el cora[$a]zón.\n\n{Coro}\n[$b]${names[i]}, [$a]Dios de amor,\n[$m]recibe nuestra adora[$e]ción.\n[$b]En cada nota y cada [$a]voz\n[$e]te damos nuestro [$a]amor.',
    });
  }
  return [
    ...songs,
    event(d, 'Sábado')..addAll({
      'status': 'Publicado',
      'items': ['s0', 's1', 's2', 's3', 's4'],
    }),
    event(dayKey(sat.subtract(const Duration(days: 7))), 'Sábado')..addAll({
      'status': 'Realizado',
      'items': ['s1', 's2'],
      'played': ['s1', 's2'],
    }),
    event(d, 'Ensayo', title: 'Ensayo general', time: '09:00'),
    {
      'id': 'notice',
      'kind': 'notice',
      'title': 'Antes del ensayo',
      'body':
          'Repasemos el coro de Un canto nuevo y la transición a En tu presencia.',
    },
    {
      'id': 'm',
      'kind': 'member',
      'title': 'Alex · Ejemplo',
      'body': 'Piano y voz',
    },
  ];
}
