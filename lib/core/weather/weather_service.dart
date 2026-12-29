/// Weather provider is deliberately undecided (DESIGN_RESEARCH.md §7).
/// Widgets depend on this interface; until a provider is chosen the app
/// shows a clearly-labelled unavailable state rather than fake data.
class WeatherReading {
  const WeatherReading({
    required this.temperatureC,
    required this.condition,
    required this.fetchedAt,
    this.place,
  });
  final double temperatureC;
  final String condition;
  final DateTime fetchedAt;
  final String? place;

  bool isStale(DateTime now) => now.difference(fetchedAt).inMinutes > 60;
}

abstract interface class WeatherService {
  Future<WeatherReading?> current({String? manualCity});
  String get providerName;
}

/// Default until a provider is approved: no network, no key, no fakes.
class UnavailableWeatherService implements WeatherService {
  const UnavailableWeatherService();
  @override
  String get providerName => 'Not configured';
  @override
  Future<WeatherReading?> current({String? manualCity}) async => null;
}
