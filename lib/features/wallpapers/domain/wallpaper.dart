/// Wallpaper source abstraction. Pixabay is the first implementation;
/// the interface exists so the provider can be swapped (licence gate,
/// DESIGN_RESEARCH.md §5).
class WallpaperItem {
  const WallpaperItem({
    required this.id,
    required this.previewUrl,
    required this.imageUrl,
    required this.pageUrl,
    required this.contributor,
    required this.tags,
    required this.width,
    required this.height,
  });

  final String id;

  /// Short-lived preview URL (Pixabay webformatURL expires in 24h).
  /// Never persist this as a favourite — store the downloaded file.
  final String previewUrl;
  final String imageUrl;

  /// Source page, linked for attribution.
  final String pageUrl;
  final String contributor;
  final String tags;
  final int width;
  final int height;

  Map<String, Object?> toJson() => {
    'id': id,
    'pageUrl': pageUrl,
    'contributor': contributor,
    'tags': tags,
    'width': width,
    'height': height,
  };
}

enum WallpaperOrder { popular, latest }

class WallpaperPage {
  const WallpaperPage({
    required this.items,
    required this.total,
    required this.page,
  });
  final List<WallpaperItem> items;
  final int total;
  final int page;
  bool get hasMore => page * 30 < total && page * 30 < 500;
}

sealed class WallpaperResult {
  const WallpaperResult();
}

class WallpaperSuccess extends WallpaperResult {
  const WallpaperSuccess(this.page, {this.fromCache = false});
  final WallpaperPage page;
  final bool fromCache;
}

/// No key configured (local dev needs --dart-define=PIXABAY_KEY=...;
/// release goes through a proxy). UI shows a configure state.
class WallpaperNotConfigured extends WallpaperResult {
  const WallpaperNotConfigured();
}

class WallpaperRateLimited extends WallpaperResult {
  const WallpaperRateLimited(this.retryAfterSeconds);
  final int? retryAfterSeconds;
}

class WallpaperFailure extends WallpaperResult {
  const WallpaperFailure(this.message);
  final String message;
}

abstract interface class WallpaperSource {
  String get name;
  String get creditLabel;
  bool get isConfigured;
  Future<WallpaperResult> search({
    String query = '',
    String? category,
    WallpaperOrder order = WallpaperOrder.popular,
    int page = 1,
  });
}

/// Download / set-wallpaper gate. OFF by default and in release until
/// written Pixabay permission is confirmed. Enable for local testing
/// with --dart-define=WALLPAPER_DOWNLOAD_ENABLED=true.
const bool kWallpaperDownloadEnabled = bool.fromEnvironment(
  'WALLPAPER_DOWNLOAD_ENABLED',
  defaultValue: false,
);
