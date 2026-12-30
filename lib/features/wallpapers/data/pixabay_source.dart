import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../core/storage/app_storage.dart';
import '../domain/wallpaper.dart';

/// Pixabay implementation of [WallpaperSource].
///
/// Key handling: the user connects their own free key in the Wallpapers
/// tab and it is saved with the app's data. Development builds may pass one
/// with `--dart-define=PIXABAY_KEY=...`. Never ship a key inside an
/// APK or the web preview (it can be extracted) and never commit one.
///
/// Rules honoured here: safesearch, vertical photos, query capped at
/// 100 chars, 24h response cache, rate-limit headers read, HTTP 429
/// surfaced as a friendly retry state, max 500 results per query.
class PixabaySource implements WallpaperSource {
  PixabaySource(this._storage, {Dio? dio, String? apiKey})
    : _dio =
          dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 15))),
      _apiKey = apiKey ?? const String.fromEnvironment('PIXABAY_KEY');

  final AppStorage _storage;
  final Dio _dio;
  final String _apiKey;

  static const _endpoint = 'https://pixabay.com/api/';
  static const _perPage = 30;
  static const _cacheTtl = Duration(hours: 24);

  @override
  String get name => 'Pixabay';

  @override
  String get creditLabel => 'Images by Pixabay contributors';

  @override
  bool get isConfigured => _apiKey.isNotEmpty;

  String _cacheKey(String q, String? c, WallpaperOrder o, int page) =>
      'pixabay_${q.toLowerCase()}_${c ?? ''}_${o.name}_$page';

  /// Asks Pixabay for a few pictures, skipping the cache, to find out
  /// whether the key works. Null means it does.
  Future<String?> checkKey() async {
    try {
      await _dio.get<Map<String, Object?>>(
        _endpoint,
        queryParameters: {'key': _apiKey, 'per_page': 3},
      );
      return null;
    } on DioException catch (e) {
      return e.response?.statusCode == 429
          ? 'Pixabay is busy with this key. Try again in a minute.'
          : _describe(e);
    } catch (_) {
      return 'Pixabay sent an answer the app does not understand.';
    }
  }

  static String _describe(DioException e) => switch (e.response) {
    // Browsers hide Pixabay's error replies, so a bad key looks the same.
    null when kIsWeb =>
      'Could not load from Pixabay. Check your key and your connection.',
    null => 'Could not reach Pixabay. Check your connection and try again.',
    // Pixabay answers 400 both for a bad key and a bad parameter, with
    // the reason as plain text.
    Response(statusCode: 400, :final data) when '$data'.contains('key') =>
      'Pixabay did not accept this key. Copy it again from pixabay.com.',
    Response(:final statusCode) => 'Pixabay request failed ($statusCode).',
  };

  @override
  Future<WallpaperResult> search({
    String query = '',
    String? category,
    WallpaperOrder order = WallpaperOrder.popular,
    int page = 1,
  }) async {
    final q = query.trim();
    final capped = q.length > 100 ? q.substring(0, 100) : q;
    final key = _cacheKey(capped, category, order, page);

    final cached = await _readCache(key);
    if (cached != null) return WallpaperSuccess(cached, fromCache: true);

    if (!isConfigured) return const WallpaperNotConfigured();

    try {
      final response = await _dio.get<Map<String, Object?>>(
        _endpoint,
        queryParameters: {
          'key': _apiKey,
          if (capped.isNotEmpty) 'q': capped,
          'image_type': 'photo',
          'orientation': 'vertical',
          'category': ?category,
          'safesearch': 'true',
          'order': order.name,
          'page': page,
          'per_page': _perPage,
        },
      );
      final data = response.data ?? const {};
      final hits = (data['hits'] as List? ?? const [])
          .map((h) => _parseHit((h as Map).cast<String, Object?>()))
          .toList();
      final total = (data['totalHits'] as num?)?.toInt() ?? hits.length;
      final result = WallpaperPage(
        items: hits,
        total: total > 500 ? 500 : total,
        page: page,
      );
      await _writeCache(key, data);
      return WallpaperSuccess(result);
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        final reset = e.response?.headers.value('x-ratelimit-reset');
        return WallpaperRateLimited(int.tryParse(reset ?? ''));
      }
      return WallpaperFailure(_describe(e));
    } catch (_) {
      return const WallpaperFailure('Something went wrong loading wallpapers.');
    }
  }

  WallpaperItem _parseHit(Map<String, Object?> h) => WallpaperItem(
    id: '${h['id']}',
    previewUrl: h['webformatURL'] as String? ?? '',
    imageUrl:
        h['largeImageURL'] as String? ?? h['webformatURL'] as String? ?? '',
    pageUrl: h['pageURL'] as String? ?? 'https://pixabay.com',
    contributor: h['user'] as String? ?? 'Pixabay contributor',
    tags: h['tags'] as String? ?? '',
    width: (h['imageWidth'] as num?)?.toInt() ?? 0,
    height: (h['imageHeight'] as num?)?.toInt() ?? 0,
  );

  Future<WallpaperPage?> _readCache(String key) async {
    final raw = await _storage.readCache(key);
    if (raw == null) return null;
    try {
      final decoded = (jsonDecode(raw) as Map).cast<String, Object?>();
      final fetchedAt = DateTime.parse(decoded['fetchedAt'] as String);
      if (DateTime.now().difference(fetchedAt) > _cacheTtl) return null;
      final data = (decoded['data'] as Map).cast<String, Object?>();
      final hits = (data['hits'] as List? ?? const [])
          .map((h) => _parseHit((h as Map).cast<String, Object?>()))
          .toList();
      final page = int.tryParse(key.split('_').last) ?? 1;
      final total = (data['totalHits'] as num?)?.toInt() ?? hits.length;
      return WallpaperPage(
        items: hits,
        total: total > 500 ? 500 : total,
        page: page,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, Map<String, Object?> data) =>
      _storage.writeCache(
        key,
        jsonEncode({
          'fetchedAt': DateTime.now().toIso8601String(),
          'data': data,
        }),
      );
}

/// Categories from the Pixabay API documentation, and their labels.
const Map<String, String> kWallpaperCategories = {
  'backgrounds': 'Backgrounds',
  'nature': 'Nature',
  'animals': 'Animals',
  'travel': 'Travel',
  'places': 'Places',
  'buildings': 'Buildings',
  'food': 'Food',
  'people': 'People',
  'sports': 'Sports',
  'science': 'Science',
  'music': 'Music',
};
