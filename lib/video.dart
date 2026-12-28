import 'device.dart' if (dart.library.js_interop) 'browser.dart';

String? videoId(String? url) {
  final u = Uri.tryParse(url?.trim() ?? '');
  if (u == null || !['http', 'https'].contains(u.scheme)) return null;
  final parts = u.pathSegments;
  String? id;
  if (u.host == 'youtu.be') {
    id = parts.firstOrNull;
  } else if ([
    'youtube.com',
    'music.youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'www.youtube-nocookie.com',
  ].contains(u.host)) {
    id = u.path == '/watch'
        ? u.queryParameters['v']
        : parts.length >= 2 &&
              ['shorts', 'embed', 'live', 'v'].contains(parts.first)
        ? parts[1]
        : null;
  }
  return RegExp(r'^[\w-]{11}$').hasMatch(id ?? '') ? id : null;
}

Future<int?> videoDuration(String id) async {
  final seconds = await readLength(id);
  return (seconds ?? 0) > 0 ? seconds : null;
}
