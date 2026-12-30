import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/nav_tiles.dart';
import '../../../app/providers.dart';
import '../../../app/top_bar.dart';
import '../data/pixabay_source.dart';
import '../domain/wallpaper.dart';

class WallpapersScreen extends ConsumerStatefulWidget {
  const WallpapersScreen({super.key});
  @override
  ConsumerState<WallpapersScreen> createState() => _WallpapersScreenState();
}

class _WallpapersScreenState extends ConsumerState<WallpapersScreen> {
  String _query = '';
  String? _category;
  WallpaperOrder _order = WallpaperOrder.popular;
  WallpaperResult? _result;
  List<WallpaperItem> _items = const [];
  int _page = 1;
  bool _loading = true;
  Timer? _debounce;

  /// Generation token: a slow stale response must never overwrite
  /// results for a newer query/category.
  int _generation = 0;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    final generation = ++_generation;
    final requestedPage = reset ? 1 : _page + 1;
    if (reset) {
      _items = const [];
      _hasMore = false;
    }
    setState(() => _loading = true);
    final result = await ref
        .read(wallpaperSourceProvider)
        .search(
          query: _query,
          category: _category,
          order: _order,
          page: requestedPage,
        );
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _result = result;
      if (result is WallpaperSuccess) {
        // Only advance the page on success, so retrying a failed
        // "load more" does not skip a page.
        _page = requestedPage;
        _hasMore = result.page.hasMore;
        _items = reset ? result.page.items : [..._items, ...result.page.items];
      }
    });
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _query = v;
      unawaited(_load(reset: true));
    });
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(wallpaperSourceProvider);
    ref.listen(pixabayKeyProvider, (_, _) => unawaited(_load(reset: true)));
    return Scaffold(
      appBar: AppTopBar(
        title: 'Wallpapers',
        subtitle: 'Photos by Pixabay contributors',
        actions: [
          IconButton(
            icon: const Icon(Icons.favorite_border),
            tooltip: 'Favourites',
            onPressed: () => context.push('/favourites'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search and filters cannot do anything without a source.
          if (_result is! WallpaperNotConfigured)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SearchBar(
                    hintText: 'Search wallpapers',
                    leading: const Icon(Icons.search),
                    onChanged: _onQuery,
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Popular'),
                          selected: _order == WallpaperOrder.popular,
                          onSelected: (_) {
                            _order = WallpaperOrder.popular;
                            unawaited(_load(reset: true));
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('Latest'),
                          selected: _order == WallpaperOrder.latest,
                          onSelected: (_) {
                            _order = WallpaperOrder.latest;
                            unawaited(_load(reset: true));
                          },
                        ),
                        const SizedBox(width: 16),
                        ChoiceChip(
                          label: const Text('All categories'),
                          selected: _category == null,
                          onSelected: (_) {
                            _category = null;
                            unawaited(_load(reset: true));
                          },
                        ),
                        for (final MapEntry(key: c, value: label)
                            in kWallpaperCategories.entries) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(label),
                            selected: _category == c,
                            onSelected: (_) {
                              _category = c;
                              unawaited(_load(reset: true));
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Visible credit wherever results appear (Pixabay rules).
                  Text(
                    source.creditLabel,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    final result = _result;
    if (_items.isEmpty && result is WallpaperNotConfigured) {
      return const _ConnectPixabay();
    }
    if (_items.isEmpty) {
      final message = switch (result) {
        WallpaperRateLimited(:final retryAfterSeconds) =>
          'Pixabay rate limit reached. Please retry${retryAfterSeconds != null ? ' in about $retryAfterSeconds seconds' : ' shortly'}.',
        WallpaperFailure(:final message) => message,
        _ => 'No wallpapers found. Try another search.',
      };
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wallpaper, size: 48),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              if (result is! WallpaperSuccess) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => _load(reset: true),
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return GridView.builder(
      padding: pagePadding(context, top: 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.55,
      ),
      itemCount: _items.length + (_hasMore || _loading ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _items.length) {
          return Center(
            child: _loading
                ? const CircularProgressIndicator()
                : OutlinedButton(
                    onPressed: () => unawaited(_load()),
                    child: const Text('Load more'),
                  ),
          );
        }
        final item = _items[i];
        return Semantics(
          button: true,
          label: 'Wallpaper by ${item.contributor}: ${item.tags}',
          child: InkWell(
            onTap: () => context.push('/wallpaper', extra: item),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: item.previewUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 520,
                    placeholder: (_, _) =>
                        const ColoredBox(color: Color(0xFFE7E1D6)),
                    errorWidget: (_, _, _) => const Icon(Icons.broken_image),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      color: Colors.black.withValues(alpha: 0.45),
                      child: Text(
                        'by ${item.contributor}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Wallpapers need a free Pixabay key. The user pastes their own; it is
/// tried once and then saved with the app's data.
class _ConnectPixabay extends ConsumerStatefulWidget {
  const _ConnectPixabay();
  @override
  ConsumerState<_ConnectPixabay> createState() => _ConnectPixabayState();
}

class _ConnectPixabayState extends ConsumerState<_ConnectPixabay> {
  final _key = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final key = _key.text.trim();
    if (key.isEmpty) {
      setState(() => _error = 'Paste your Pixabay key first.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final error = await ref.read(pixabayFactoryProvider)(key).checkKey();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = error;
    });
    if (error == null) ref.read(pixabayKeyProvider.notifier).set(key);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: pagePadding(context, top: 24),
      children: [
        const Icon(Icons.wallpaper, size: 48),
        const SizedBox(height: 16),
        Text(
          'Connect Pixabay',
          textAlign: TextAlign.center,
          style: text.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text(
          'Wallpaper photos come from Pixabay, which gives everyone a free '
          'key. Sign in at pixabay.com/api/docs, copy the key shown next to '
          '"key (required)", and paste it here.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _key,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _checking ? null : unawaited(_connect()),
          decoration: InputDecoration(
            labelText: 'Pixabay key',
            errorText: _error,
            errorMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _checking ? null : _connect,
          child: Text(_checking ? 'Checking…' : 'Connect'),
        ),
        const SizedBox(height: 12),
        Text(
          'The key is saved with the app\'s data and sent only to Pixabay. '
          'You can disconnect it in Settings.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class WallpaperDetailScreen extends ConsumerWidget {
  const WallpaperDetailScreen({super.key, required this.item});
  final WallpaperItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favourites = ref.watch(favouritesProvider);
    final isFav = favourites.any((f) => f['id'] == item.id);
    return Scaffold(
      appBar: AppTopBar(
        title: 'Wallpaper',
        actions: [
          IconButton(
            icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
            tooltip: isFav ? 'Remove favourite' : 'Favourite',
            onPressed: () => ref.read(favouritesProvider.notifier).toggle(item),
          ),
        ],
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 0.55,
            child: CachedNetworkImage(
              imageUrl: item.imageUrl,
              fit: BoxFit.cover,
              memCacheWidth: 1080,
              placeholder: (_, _) => const ColoredBox(color: Color(0xFFE7E1D6)),
              errorWidget: (_, _, _) =>
                  const Icon(Icons.broken_image, size: 48),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.tags, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                // Contributor + source link on the detail screen.
                Text('Photo by ${item.contributor} on Pixabay'),
                SelectableText(
                  item.pageUrl,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                if (kWallpaperDownloadEnabled) ...[
                  FilledButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.download),
                    label: const Text('Download (flag on — wiring next phase)'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.wallpaper),
                    label: const Text(
                      'Set as wallpaper (flag on — wiring next phase)',
                    ),
                  ),
                ] else
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Download and set-wallpaper are turned off until written '
                        'Pixabay permission is confirmed. Browsing and favourites work now.',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FavouritesScreen extends ConsumerWidget {
  const FavouritesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favourites = ref.watch(favouritesProvider);
    return Scaffold(
      appBar: const AppTopBar(title: 'Favourites & downloads'),
      body: favourites.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.favorite_border, size: 44),
                    const SizedBox(height: 14),
                    const Text(
                      'No favourites yet. Heart a wallpaper and its credit '
                      'will be kept here. Downloaded images are stored as '
                      'files on your device, never as expiring links.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.go('/wallpapers'),
                      child: const Text('Browse wallpapers'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              itemCount: favourites.length,
              itemBuilder: (context, i) {
                final f = favourites[i];
                return ListTile(
                  leading: const Icon(Icons.favorite),
                  title: Text('${f['tags'] ?? 'Wallpaper'}'),
                  subtitle: Text('by ${f['contributor']} · ${f['pageUrl']}'),
                );
              },
            ),
    );
  }
}
