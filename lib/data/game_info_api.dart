import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/deal.dart';
import 'cheapshark_api.dart';

class GameInfo {
  const GameInfo(
    this.summary,
    this.genres,
    this.banner,
    this.brazilPrice, {
    this.baseGameTitle,
  });
  final String summary, genres, banner;
  final double? brazilPrice;
  final String? baseGameTitle;
}

class GameInfoApi {
  GameInfoApi(this.client);
  final http.Client client;

  Future<Map<String, dynamic>> _steam(
    String path,
    Map<String, String> query, {
    String language = 'brazilian',
  }) async {
    final response = await client
        .get(
          Uri.https('store.steampowered.com', path, {
            'cc': 'br',
            'l': language,
            ...query,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw const ApiFailure('A Steam está indisponível.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map<String, dynamic>) {
      throw const ApiFailure('Resposta inválida da Steam.');
    }
    return data;
  }

  Future<GameInfo?> lookup(Deal deal) async {
    // A CheapShark usa steamAppID também para certas ofertas de pacotes.
    final asset = _steamAsset(deal.thumb);
    if (asset != null && asset.$1 == 'subs') {
      final info = await _package(asset.$2);
      if (info != null) return info;
    } else {
      final id =
          Deal.validSteamId(deal.steamAppId) ??
          asset?.$2 ??
          await CheapSharkApi(client).steamIdFor(deal.gameId);
      if (id != null) {
        final info = await _app(id);
        if (info != null && info.summary.isNotEmpty) return info;
      }
    }

    final exact = await _find(deal.title);
    if (exact != null) {
      if (exact.$1 == 'sub') return _package(exact.$2);
      final info = await _app(exact.$2);
      if (info != null && info.summary.isNotEmpty) return info;
    }

    // O resumo do jogo base é identificado na tela e nunca fornece
    // um preço regional para outra edição.
    final baseTitle = deal.title.replaceFirst(_editionSuffix, '').trim();
    if (baseTitle == deal.title.trim() || baseTitle.isEmpty) return null;
    final words = baseTitle.split(RegExp(r'\s+'));
    final base =
        await _find(baseTitle) ??
        (words.length > 2
            ? await _find(
                baseTitle,
                term: words.sublist(words.length - 2).join(' '),
              )
            : null);
    if (base == null || base.$1 != 'app') return null;
    return _app(base.$2, baseTitle: baseTitle);
  }

  (String, String)? _steamAsset(String thumb) {
    final uri = Uri.tryParse(thumb);
    if (uri == null ||
        !['steamstatic.com', 'steampowered.com'].any(
          (domain) => uri.host == domain || uri.host.endsWith('.$domain'),
        )) {
      return null;
    }
    final match = RegExp(r'/(apps|subs)/([1-9][0-9]*)/').firstMatch(uri.path);
    return match == null ? null : (match[1]!, match[2]!);
  }

  static final _editionSuffix = RegExp(
    r'\s*[-:–]?\s+((digital\s+)?deluxe|gold|ultimate|complete|standard|legendary|definitive|ragnarok)\s+edition\s*$',
    caseSensitive: false,
  );

  String _titleKey(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r"['’®™©]"), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  Future<(String, String)?> _find(String title, {String? term}) async {
    final matches = await _steam('/api/storesearch/', {
      'term': term ?? title,
    }, language: 'english');
    final items = matches['items'];
    if (items is! List) return null;
    final exact = <(String, String)>{};
    final key = _titleKey(title);
    for (final item in items.whereType<Map>()) {
      final id = Deal.validSteamId(item['id']);
      final type = item['type'] ?? 'app';
      if (id != null &&
          (type == 'app' || type == 'sub') &&
          _titleKey(item['name']?.toString() ?? '') == key) {
        exact.add((type as String, id));
      }
    }
    return exact.length == 1 ? exact.single : null;
  }

  Future<Map<String, dynamic>?> _details(
    String path,
    String parameter,
    String id, {
    String language = 'brazilian',
  }) async {
    final result = (await _steam(path, {
      parameter: id,
    }, language: language))[id];
    if (result is! Map || result['success'] != true) return null;
    final data = result['data'];
    return data is Map<String, dynamic> ? data : null;
  }

  Future<GameInfo?> _app(String id, {String? baseTitle}) async {
    final data = await _details('/api/appdetails', 'appids', id);
    if (data == null) return null;
    var summary = _description(data);
    if (summary.isEmpty) {
      final english = await _details(
        '/api/appdetails',
        'appids',
        id,
        language: 'english',
      );
      if (english != null) summary = _description(english);
    }
    return GameInfo(
      summary,
      (data['genres'] is List ? data['genres'] as List : const [])
          .whereType<Map>()
          .map((g) => g['description'])
          .whereType<String>()
          .join(' · '),
      data['header_image']?.toString() ?? '',
      baseTitle == null ? _brazilPrice(data['price_overview']) : null,
      baseGameTitle: baseTitle,
    );
  }

  Future<GameInfo?> _package(String id) async {
    final data = await _details('/api/packagedetails', 'packageids', id);
    if (data == null) return null;
    final apps = data['apps'];
    final names = apps is List
        ? apps
              .whereType<Map>()
              .map((app) => app['name'])
              .whereType<String>()
              .toList()
        : <String>[];
    var summary = _plainText(data['page_content']?.toString() ?? '');
    if (summary.isEmpty && names.isNotEmpty) {
      final included = names.take(6).join(', ');
      final other = names.length > 6 ? ' e mais ${names.length - 6} itens' : '';
      summary = 'O pacote inclui $included$other.';
    }
    return GameInfo(
      _excerpt(summary),
      '',
      data['header_image']?.toString() ?? '',
      _brazilPrice(data['price']),
    );
  }

  double? _brazilPrice(Object? price) {
    if (price is! Map || price['currency'] != 'BRL') return null;
    final cents = price['final'];
    return cents is num && cents >= 0 ? cents / 100 : null;
  }

  String _description(Map<String, dynamic> data) {
    for (final key in [
      'short_description',
      'about_the_game',
      'detailed_description',
    ]) {
      final text = _plainText(data[key]?.toString() ?? '');
      if (text.isNotEmpty) return _excerpt(text);
    }
    return '';
  }

  String _excerpt(String text) {
    const limit = 520;
    if (text.length <= limit) return text;
    final end = text.lastIndexOf(' ', limit);
    return '${text.substring(0, end > 0 ? end : limit)}…';
  }

  String _plainText(String input) {
    const entities = {
      'amp': '&',
      'lt': '<',
      'gt': '>',
      'quot': '"',
      'apos': "'",
      'nbsp': ' ',
      'ndash': '–',
      'mdash': '—',
      'rsquo': '’',
      'lsquo': '‘',
      'rdquo': '”',
      'ldquo': '“',
      'hellip': '…',
    };
    return input
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAllMapped(RegExp(r'&(#x[\da-fA-F]+|#\d+|\w+);'), (match) {
          final key = match[1]!;
          if (!key.startsWith('#')) return entities[key] ?? match[0]!;
          final hex = key.startsWith('#x');
          final n = int.tryParse(
            key.substring(hex ? 2 : 1),
            radix: hex ? 16 : 10,
          );
          return n != null && n >= 0 && n <= 0x10ffff
              ? String.fromCharCode(n)
              : match[0]!;
        })
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
