import 'dart:convert';

import 'package:dio/dio.dart';

import '../storage/app_storage.dart';
import 'weather_service.dart';

/// Extended reading returned by [OpenMeteoWeatherService] with high/low
/// and hourly slots for the `Weather Now` widget.
class DetailedWeatherReading extends WeatherReading {
  const DetailedWeatherReading({
    required super.temperatureC,
    required super.condition,
    required super.fetchedAt,
    super.place,
    required this.highC,
    required this.lowC,
    required this.hourly,
    this.isDay = true,
  });

  final double highC;
  final double lowC;

  /// Up to 5 `"HH:MM|tempC"` entries.
  final List<String> hourly;

  /// Whether the sun is up at the place itself.
  final bool isDay;

  Map<String, Object?> toJson() => {
    'tempC': temperatureC,
    'condition': condition,
    'fetchedAt': fetchedAt.toIso8601String(),
    'place': place,
    'highC': highC,
    'lowC': lowC,
    'hourly': hourly,
    'isDay': isDay,
  };

  static DetailedWeatherReading? fromJson(Map<String, Object?> json) {
    final temp = json['tempC'];
    final cond = json['condition'];
    final fetched = json['fetchedAt'];
    if (temp is! num || cond is! String || fetched is! String) return null;
    final dt = DateTime.tryParse(fetched);
    if (dt == null) return null;
    return DetailedWeatherReading(
      temperatureC: temp.toDouble(),
      condition: cond,
      fetchedAt: dt,
      place: json['place'] is String ? json['place'] as String : null,
      highC: (json['highC'] is num)
          ? (json['highC'] as num).toDouble()
          : temp.toDouble(),
      lowC: (json['lowC'] is num)
          ? (json['lowC'] as num).toDouble()
          : temp.toDouble(),
      hourly: [
        if (json['hourly'] is List)
          for (final e in json['hourly'] as List)
            if (e is String) e,
      ],
      isDay: json['isDay'] != false,
    );
  }
}

/// Keyless live weather via Open-Meteo (geocoding + forecast) with 30-min cache.
class OpenMeteoWeatherService implements WeatherService {
  OpenMeteoWeatherService(this._storage, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 8),
            ),
          );

  final AppStorage _storage;
  final Dio _dio;

  final Map<String, Future<DetailedWeatherReading?>> _inFlight = {};

  @override
  String get providerName => 'Open-Meteo';

  @override
  Future<WeatherReading?> current({String? manualCity}) =>
      fetchDetailed(city: manualCity);

  Future<DetailedWeatherReading?> _readCached(String key) async {
    final cachedRaw = await _storage.readCache(key);
    if (cachedRaw == null) return null;
    try {
      return DetailedWeatherReading.fromJson(
        (jsonDecode(cachedRaw) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return null;
    }
  }

  bool _isFresh(DetailedWeatherReading reading) {
    final diff = DateTime.now().difference(reading.fetchedAt);
    return !diff.isNegative && diff.inMinutes < 30;
  }

  Future<DetailedWeatherReading?> fetchDetailed({String? city}) {
    final query = (city ?? '').trim();
    if (query.isEmpty) return Future.value();
    final cacheKey = 'weather_${query.toLowerCase()}';
    return _inFlight[cacheKey] ??= _fetchDetailed(
      query,
      cacheKey,
    ).whenComplete(() => _inFlight.remove(cacheKey));
  }

  Future<DetailedWeatherReading?> _fetchDetailed(
    String query,
    String cacheKey,
  ) async {
    final cached = await _readCached(cacheKey);
    if (cached != null && _isFresh(cached)) return cached;

    try {
      final geo = await _dio.get<Map<String, Object?>>(
        'https://geocoding-api.open-meteo.com/v1/search',
        queryParameters: {'name': query, 'count': 1, 'format': 'json'},
      );
      final results = geo.data?['results'];
      if (results is! List || results.isEmpty) return null;
      final first = (results.first as Map).cast<String, Object?>();
      final lat = (first['latitude'] as num?)?.toDouble();
      final lon = (first['longitude'] as num?)?.toDouble();
      final place = first['name'] as String? ?? query;
      if (lat == null || lon == null) return null;

      return await _fetchByCoordinates(
        lat,
        lon,
        placeName: place,
        key: cacheKey,
        staleFallback: cached,
      );
    } catch (_) {
      return cached;
    }
  }

  /// Fetch live weather directly from device GPS/network coordinates.
  Future<DetailedWeatherReading?> fetchByCoordinates(
    double lat,
    double lon, {
    String? placeName,
    String? cacheKey,
  }) async {
    final key =
        cacheKey ??
        'weather_${lat.toStringAsFixed(2)}_${lon.toStringAsFixed(2)}';
    return _inFlight[key] ??= () async {
      final cached = await _readCached(key);
      if (cached != null && _isFresh(cached)) return cached;
      return _fetchByCoordinates(
        lat,
        lon,
        placeName: placeName,
        key: key,
        staleFallback: cached,
      );
    }().whenComplete(() => _inFlight.remove(key));
  }

  Future<DetailedWeatherReading?> _fetchByCoordinates(
    double lat,
    double lon, {
    required String key,
    String? placeName,
    DetailedWeatherReading? staleFallback,
  }) async {
    try {
      final forecast = await _dio.get<Map<String, Object?>>(
        'https://api.open-meteo.com/v1/forecast',
        queryParameters: {
          'latitude': lat,
          'longitude': lon,
          'current': 'temperature_2m,weather_code,is_day',
          'daily': 'temperature_2m_max,temperature_2m_min',
          'hourly': 'temperature_2m',
          'forecast_days': 2,
          'timezone': 'auto',
        },
      );
      final data = forecast.data;
      if (data == null) return staleFallback;

      final current = (data['current'] as Map?)?.cast<String, Object?>();
      final daily = (data['daily'] as Map?)?.cast<String, Object?>();
      final hourlyMap = (data['hourly'] as Map?)?.cast<String, Object?>();
      if (current == null) return staleFallback;

      final temp = (current['temperature_2m'] as num?)?.toDouble();
      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      if (temp == null) return staleFallback;

      double pickDaily(String k, double fallback) {
        final list = daily?[k];
        if (list is List && list.isNotEmpty && list.first is num) {
          return (list.first as num).toDouble();
        }
        return fallback;
      }

      final times = hourlyMap?['time'] is List
          ? hourlyMap!['time'] as List
          : const [];
      final temps = hourlyMap?['temperature_2m'] is List
          ? hourlyMap!['temperature_2m'] as List
          : const [];
      // Compare in the place's own time, which may not be the phone's.
      final nowAt = current['time'] is String
          ? (current['time'] as String).split(':').first
          : DateTime.now().toIso8601String().split(':').first;
      final hourlySlots = <String>[];
      for (var i = 0; i < times.length && i < temps.length; i++) {
        final tStr = times[i];
        final v = temps[i];
        if (tStr is! String || v is! num) continue;
        final hourPart = tStr.split('T').last.split(':').first;
        final h = int.tryParse(hourPart) ?? -1;
        if (tStr.compareTo(nowAt) >= 0) {
          final label = hourlySlots.isEmpty
              ? 'Now'
              : '${h.toString().padLeft(2, '0')}:00';
          hourlySlots.add('$label|${v.round()}');
          if (hourlySlots.length == 5) break;
        }
      }

      final reading = DetailedWeatherReading(
        temperatureC: temp,
        condition: wmoCondition(code),
        fetchedAt: DateTime.now(),
        place: placeName ?? 'Current location',
        highC: pickDaily('temperature_2m_max', temp),
        lowC: pickDaily('temperature_2m_min', temp),
        hourly: hourlySlots,
        isDay: current['is_day'] != 0,
      );
      await _storage.writeCache(key, jsonEncode(reading.toJson()));
      return reading;
    } catch (_) {
      return staleFallback;
    }
  }
}

String wmoCondition(int code) => switch (code) {
  0 => 'Clear sky',
  1 || 2 => 'Partly cloudy',
  3 => 'Overcast',
  45 || 48 => 'Fog',
  51 || 53 || 55 || 56 || 57 => 'Drizzle',
  61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => 'Rain',
  71 || 73 || 75 || 77 || 85 || 86 => 'Snow',
  95 || 96 || 99 => 'Thunderstorm',
  _ => 'Cloudy',
};
