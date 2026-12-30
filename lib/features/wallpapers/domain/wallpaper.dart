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
    this.videoUrl = '',
    this.publicDomain = false,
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

  /// The clip to play, or '' for a photo.
  final String videoUrl;

  /// Free for any use, so the app itself may save it or set it as the
  /// wallpaper. See [isPublicDomainUpload].
  final bool publicDomain;
  bool get isVideo => videoUrl.isNotEmpty;

  Map<String, Object?> toJson() => {
    'id': id,
    'pageUrl': pageUrl,
    'contributor': contributor,
    'tags': tags,
    'width': width,
    'height': height,
    if (isVideo) 'video': true,
  };
}

enum WallpaperKind { photos, videos }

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
  Future<WallpaperResult> search({
    WallpaperKind kind = WallpaperKind.photos,
    String query = '',
    String? category,
    WallpaperOrder order = WallpaperOrder.popular,
    int page = 1,
  });
}

/// Whether the file behind [url] is old enough to be public domain.
///
/// Pixabay's terms (pixabay.com/service/terms) put everything published
/// before 9 January 2019 under CC0, and do not let an app hand out newer
/// files unchanged as wallpapers. The API gives no publishing date, but
/// file addresses carry the upload date (`/photo/2013/10/15/`).
/// Publishing comes some time after uploading, hence the earlier limit.
bool isPublicDomainUpload(String url) {
  final date = RegExp(r'/photo/(\d{4})/(\d\d)/').firstMatch(url);
  if (date == null) return false;
  return '${date[1]}-${date[2]}'.compareTo('2018-10') < 0;
}
