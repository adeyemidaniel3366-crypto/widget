import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/storage/app_storage.dart';
import '../domain/wallpaper.dart';

/// Pixabay implementation of [WallpaperSource].
///
/// The app's own key is built in, by the owner's choice, so nobody has
/// to type one. It is therefore public: anyone can read it here or in the
/// APK, and all users share its request limit. Replace it below, or build
/// with `--dart-define=PIXABAY_KEY=...`, if it is ever abused.
///
/// Rules honoured here: safesearch, vertical photos, query capped at
/// 100 chars, 24h response cache, rate-limit headers read, HTTP 429
/// surfaced as a friendly retry state, max 500 results per query.
class PixabaySource implements WallpaperSource {
  PixabaySource(this._storage, {Dio? dio, String? apiKey})
    : _dio =
          dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 15))),
      _apiKey = apiKey ?? _builtInKey;

  static const _builtInKey = String.fromEnvironment(
    'PIXABAY_KEY',
    defaultValue: '55805255-47f21827207d7bb0a1a141efd',
  );

  final AppStorage _storage;
  final Dio _dio;
  final String _apiKey;

  static const _photos = 'https://pixabay.com/api/';
  static const _videos = 'https://pixabay.com/api/videos/';
  static const _perPage = 30;
  static const _cacheTtl = Duration(hours: 24);

  @override
  String get name => 'Pixabay';

  String _cacheKey(
    WallpaperKind kind,
    String q,
    String? c,
    WallpaperOrder o,
    int page,
  ) =>
      'pixabay_${kind == WallpaperKind.videos ? 'videos_' : ''}'
      '${q.toLowerCase()}_${c ?? ''}_${o.name}_$page';

  static String _describe(DioException e) => switch (e.response) {
    null => 'Could not reach Pixabay. Check your connection and try again.',
    // Pixabay answers 400 both for a bad key and a bad parameter, with
    // the reason as plain text.
    Response(statusCode: 400, :final data) when '$data'.contains('key') =>
      'Pixabay did not accept the app\'s key. Look for an app update.',
    Response(:final statusCode) => 'Pixabay request failed ($statusCode).',
  };

  @override
  Future<WallpaperResult> search({
    WallpaperKind kind = WallpaperKind.photos,
    String query = '',
    String? category,
    WallpaperOrder order = WallpaperOrder.popular,
    int page = 1,
  }) async {
    final q = query.trim();
    final capped = q.length > 100 ? q.substring(0, 100) : q;
    final key = _cacheKey(kind, capped, category, order, page);

    final cached = await _readCache(key);
    if (cached != null) return WallpaperSuccess(cached, fromCache: true);

    try {
      final response = await _dio.get<Map<String, Object?>>(
        kind == WallpaperKind.photos ? _photos : _videos,
        queryParameters: {
          'key': _apiKey,
          if (capped.isNotEmpty) 'q': capped,
          // Pixabay cannot filter videos by shape.
          if (kind == WallpaperKind.photos) ...{
            'image_type': 'photo',
            'orientation': 'vertical',
          },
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
          .whereType<WallpaperItem>()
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

  WallpaperItem? _parseHit(Map<String, Object?> h) {
    final common = (
      pageUrl: h['pageURL'] as String? ?? 'https://pixabay.com',
      contributor: h['user'] as String? ?? 'Pixabay contributor',
      tags: h['tags'] as String? ?? '',
    );
    if (h['videos'] case final Map<Object?, Object?> sizes) {
      // Medium is sharp on a phone without costing much data. Some clips
      // miss a size, which then has an empty address.
      final files = [
        for (final size in const ['medium', 'small', 'tiny', 'large'])
          if (sizes[size]
              case {'url': final String url} && final Map<Object?, Object?> file
              when url.isNotEmpty)
            file,
      ];
      final file = files.firstOrNull;
      final videoUrl = file?['url'] as String?;
      if (file == null || videoUrl == null || videoUrl.isEmpty) {
        return null;
      }
      final still = file['thumbnail'] as String? ?? '';
      return WallpaperItem(
        id: 'video-${h['id']}',
        previewUrl: still,
        imageUrl: still,
        videoUrl: videoUrl,
        pageUrl: common.pageUrl,
        contributor: common.contributor,
        tags: common.tags,
        width: (file['width'] as num?)?.toInt() ?? 0,
        height: (file['height'] as num?)?.toInt() ?? 0,
      );
    }
    return WallpaperItem(
      id: '${h['id']}',
      previewUrl: h['webformatURL'] as String? ?? '',
      imageUrl:
          h['largeImageURL'] as String? ?? h['webformatURL'] as String? ?? '',
      pageUrl: common.pageUrl,
      contributor: common.contributor,
      tags: common.tags,
      width: (h['imageWidth'] as num?)?.toInt() ?? 0,
      height: (h['imageHeight'] as num?)?.toInt() ?? 0,
      publicDomain: isPublicDomainUpload(h['previewURL'] as String? ?? ''),
    );
  }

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
          .whereType<WallpaperItem>()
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
