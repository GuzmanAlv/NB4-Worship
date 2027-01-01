import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'music.dart';
import 'video.dart';
import 'device.dart' if (dart.library.js_interop) 'browser.dart';
import 'score_import.dart';
part 'store.dart';
part 'program.dart';
part 'pages.dart';
part 'song.dart';
part 'structure.dart';
part 'edit.dart';

const green = Color(0xff29e39a),
    muted = Color(0xffa2afa9),
    panel = Color(0xff191e1d);
const states = ['Dominada', 'En aprendizaje', 'Propuesta'];
const labels = ['Inicio', 'Agenda', 'Cancionero', 'Repertorios', 'Más'];
const icons = [
  Icons.home_rounded,
  Icons.calendar_month_rounded,
  Icons.library_music_rounded,
  Icons.queue_music_rounded,
  Icons.menu_rounded,
];
typedef RowData = Map<String, dynamic>;
final nav = GlobalKey<NavigatorState>();
final messenger = GlobalKey<ScaffoldMessengerState>();
void say(String s) {
  messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(s)));
}

Future<T?> push<T>(Widget w) =>
    nav.currentState!.push<T>(MaterialPageRoute(builder: (_) => w));
void pop() => nav.currentState!.pop();
late SharedPreferences prefs;
late Store db;
SupabaseClient get client => Supabase.instance.client;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://fwwjylcjtudozrenzcdw.supabase.co',
    ),
    publishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_K-leGvmtHHwMzcg_590-ew_hMyWT696',
    ),
  );
  db = Store();
  db.load();
  runApp(const Worship());
}

class Worship extends StatelessWidget {
  const Worship({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: db,
    builder: (_, child) {
      final light = prefs.getBool('light') ?? false;
      final scheme =
          ColorScheme.fromSeed(
            seedColor: green,
            brightness: light ? Brightness.light : Brightness.dark,
          ).copyWith(
            primary: light ? const Color(0xff006849) : green,
            onPrimary: light ? Colors.white : Colors.black,
            surface: light ? Colors.white : panel,
          );
      return MaterialApp(
        title: 'NB4 Worship',
        debugShowCheckedModeBanner: false,
        navigatorKey: nav,
        scaffoldMessengerKey: messenger,
        theme: ThemeData(
          colorScheme: scheme,
          scaffoldBackgroundColor: light
              ? const Color(0xfff0f5f2)
              : const Color(0xff0d1110),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.transparent,
            scrolledUnderElevation: 0,
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              minimumSize: const Size(44, 46),
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: scheme.onSurface.withValues(alpha: .055),
            border: OutlineInputBorder(
              borderSide: BorderSide.none,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        home: const Shell(),
      );
    },
  );
}

Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;
Widget title(String s, [double size = 21]) => Text(
  s,
  style: TextStyle(
    fontWeight: FontWeight.w800,
    fontSize: size,
    letterSpacing: -.6,
  ),
);
Widget gap([double h = 14]) => SizedBox(height: h, width: h);
Widget box(BuildContext c, Widget child, {double padding = 16}) => Container(
  padding: EdgeInsets.all(padding),
  decoration: BoxDecoration(
    color: Theme.of(c).colorScheme.surface,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: muted.withValues(alpha: .12)),
  ),
  child: Material(type: MaterialType.transparency, child: child),
);
Widget line(
  String t,
  IconData icon,
  VoidCallback onTap, {
  String? sub,
  Widget? end,
}) => Material(
  type: MaterialType.transparency,
  child: ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: Icon(icon),
    title: Text(t),
    subtitle: sub == null ? null : Text(sub),
    trailing: end ?? const Icon(Icons.chevron_right),
    onTap: onTap,
  ),
);
Widget page(String t, List<Widget> children, {List<Widget>? actions}) =>
    Scaffold(
      appBar: AppBar(title: title(t), actions: actions),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
              children: children,
            ),
          ),
        ),
      ),
    );
Widget reactive(Widget Function(BuildContext) fn) =>
    ListenableBuilder(listenable: db, builder: (c, _) => fn(c));

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  void go(int i) {
    if (tab == i) return;
    setState(() => tab = i);
    db.onTabChanged();
  }

  @override
  Widget build(BuildContext context) => reactive((c) {
    final wide = MediaQuery.sizeOf(c).width >= 930;
    final name = db.guest
        ? 'Iniciar sesión'
        : db.admin
        ? 'Administrador'
        : db.name;
    final account = ActionChip(
      avatar: Icon(
        db.guest ? Icons.person_outline : Icons.account_circle_outlined,
        size: 18,
      ),
      label: Text(name, overflow: TextOverflow.ellipsis),
      onPressed: accountPage,
    );
    final brand = Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset('assets/branding/nb4_worship.png', width: 44),
        ),
        gap(10),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: title('NB4 Worship', 19),
          ),
        ),
      ],
    );
    final body = switch (tab) {
      0 => Home(go),
      1 => Agenda(),
      2 => Library(),
      3 => Sets(),
      _ => more(c),
    };
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              Container(
                width: 236,
                color: Theme.of(c).colorScheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 28, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    brand,
                    gap(36),
                    for (int i = 0; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: i == tab
                              ? accent(c).withValues(alpha: .12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            selected: i == tab,
                            leading: Icon(icons[i]),
                            title: Text(
                              labels[i],
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onTap: () => go(i),
                          ),
                        ),
                      ),
                    const Spacer(),
                    const Divider(),
                    line(
                      'Mi cuenta',
                      Icons.person_outline,
                      accountPage,
                      sub: db.guest
                          ? 'Acceso público'
                          : db.admin
                          ? 'Administrador'
                          : 'Integrante',
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1300),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: wide ? 34 : 16),
                    child: Column(
                      children: [
                        SizedBox(
                          height: wide ? 88 : 68,
                          child: Row(
                            children: [
                              Expanded(
                                child: wide
                                    ? title(labels[tab], 30)
                                    : FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: title('NB4 Worship', 19),
                                      ),
                              ),
                              IconButton(
                                tooltip: 'Avisos',
                                onPressed: () => posts('notice'),
                                icon: const Icon(
                                  Icons.notifications_none_rounded,
                                ),
                              ),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: wide
                                      ? 240
                                      : MediaQuery.sizeOf(c).width * .45,
                                ),
                                child: account,
                              ),
                            ],
                          ),
                        ),
                        if (db.offline)
                          const Text(
                            'Sin sincronizar · Solo contenido guardado',
                          ),
                        Expanded(child: body),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              height: 68,
              labelTextStyle: const WidgetStatePropertyAll(
                TextStyle(fontSize: 11),
              ),
              selectedIndex: tab,
              onDestinationSelected: go,
              indicatorColor: green.withValues(alpha: .22),
              destinations: [
                for (int i = 0; i < 5; i++)
                  NavigationDestination(
                    icon: Icon(icons[i]),
                    label: ['Inicio', 'Agenda', 'Cantos', 'Listas', 'Más'][i],
                  ),
              ],
            ),
    );
  });
}
