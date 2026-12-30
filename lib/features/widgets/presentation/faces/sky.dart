import 'package:material_ui/material_ui.dart';

/// Sky colours behind weather, sun and city faces: the content brings
/// the colour. Every stop is dark enough for white text (see tests).
abstract final class Sky {
  static const day = [Color(0xFF174A86), Color(0xFF2565A8)];
  static const twilight = [Color(0xFF35285C), Color(0xFF8A4038)];
  static const night = [Color(0xFF0B1433), Color(0xFF263063)];
  static const cloud = [Color(0xFF394858), Color(0xFF4C5E70)];
  static const rain = [Color(0xFF1F3347), Color(0xFF38546E)];
  static const storm = [Color(0xFF1C2033), Color(0xFF3B3D5A)];
  static const snow = [Color(0xFF38607F), Color(0xFF486B85)];

  static const all = [day, twilight, night, cloud, rain, storm, snow];

  /// Text colours on any of the skies.
  static const ink = Color(0xFFFFFFFF);
  static const inkMuted = Color(0xD9FFFFFF);
  static const sun = Color(0xFFFFD166);

  /// The sky at a local [hour] (0 to 24).
  static List<Color> at(double hour, {double rise = 6, double set = 19}) {
    if ((hour - rise).abs() < 0.75 || (hour - set).abs() < 0.75) {
      return twilight;
    }
    return hour > rise && hour < set ? day : night;
  }

  static List<Color> forWeather(String condition, {required bool isDay}) {
    final c = condition.toLowerCase();
    bool has(List<String> words) => words.any(c.contains);
    if (has(['thunder', 'storm'])) return storm;
    if (has(['rain', 'drizzle', 'shower'])) return rain;
    if (has(['snow', 'sleet', 'ice'])) return snow;
    if (!isDay) return night;
    if (has(['overcast', 'fog', 'mist', 'haze']) || c == 'cloudy') {
      return cloud;
    }
    return day;
  }
}

BoxDecoration skyDecoration(List<Color> colors, {BorderRadius? radius}) =>
    BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      borderRadius: radius,
    );
