import 'package:material_ui/material_ui.dart';

enum WidgetCategory {
  clock('Clock & date'),
  glance('At a glance'),
  productivity('Productivity'),
  media('Photo & music'),
  system('System'),
  wellbeing('Health & money');

  const WidgetCategory(this.label);
  final String label;
}

/// One widget design in the gallery. Every design also ships as an
/// Android home-screen widget (see native_widget_bridge.dart).
class WidgetDesign {
  const WidgetDesign({
    required this.id,
    required this.name,
    required this.category,
    required this.tagline,
    required this.icon,
    required this.sizes,
    required this.permissions,
  });

  final String id;
  final String name;
  final WidgetCategory category;
  final String tagline;
  final IconData icon;

  /// The one Android places first, then what it can be resized to.
  final List<String> sizes;

  /// Human-readable permission note, requested only when needed.
  final String permissions;
}

/// The sizes Android offers, in home-screen cells.
const List<String> kWidgetSizes = ['2x2', '4x2', '4x4'];

String sizeLabel(String size) => size.replaceFirst('x', '×');

/// Widgets whose content comes from the phone, not from typing.
const Set<String> kDeviceSourced = {
  'today_glance',
  'month_calendar',
  'weather_now',
  'battery_ring',
  'quick_toggles',
  'now_playing',
  'favourite_contacts',
  'app_shortcuts',
  'steps_activity',
  'sun_moon',
  'photo_frame',
  'photo_slideshow',
  'agenda',
};

const List<WidgetDesign> kWidgetCatalog = [
  WidgetDesign(
    id: 'stacked_clock',
    name: 'Stacked Clock',
    category: WidgetCategory.clock,
    tagline: 'Hour over minutes, huge numerals',
    icon: Icons.schedule,
    sizes: ['4x2', '2x2'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'today_glance',
    name: 'Today Glance',
    category: WidgetCategory.glance,
    tagline: 'Date, next event and temperature',
    icon: Icons.today,
    sizes: ['4x2', '2x2'],
    permissions: 'Calendar and location, only if you connect them',
  ),
  WidgetDesign(
    id: 'month_calendar',
    name: 'Month Calendar',
    category: WidgetCategory.clock,
    tagline: 'Month grid and agenda',
    icon: Icons.calendar_month,
    sizes: ['4x4', '4x2', '2x2'],
    permissions: 'Calendar, only if you connect your events',
  ),
  WidgetDesign(
    id: 'weather_now',
    name: 'Weather Now',
    category: WidgetCategory.glance,
    tagline: 'Temperature hero, hourly strip',
    icon: Icons.wb_sunny,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'Location, only if you use it instead of a city',
  ),
  WidgetDesign(
    id: 'battery_ring',
    name: 'Battery Ring',
    category: WidgetCategory.system,
    tagline: 'Expressive ring, charging state',
    icon: Icons.battery_charging_full,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'tasks',
    name: 'Tasks',
    category: WidgetCategory.productivity,
    tagline: 'Checklist you can tick off in place',
    icon: Icons.checklist,
    sizes: ['4x2', '4x4', '2x2'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'pinned_note',
    name: 'Pinned Note',
    category: WidgetCategory.productivity,
    tagline: 'One sticky note, quick capture',
    icon: Icons.sticky_note_2,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'daily_quote',
    name: 'Daily Quote',
    category: WidgetCategory.glance,
    tagline: 'A typographic card a day',
    icon: Icons.format_quote,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'photo_frame',
    name: 'Photo Frame',
    category: WidgetCategory.media,
    tagline: 'Expressive shape crops',
    icon: Icons.photo_library,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; you choose the photo',
  ),
  WidgetDesign(
    id: 'countdown',
    name: 'Countdown',
    category: WidgetCategory.clock,
    tagline: 'Days left and how far along you are',
    icon: Icons.hourglass_bottom,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'quick_toggles',
    name: 'Quick Toggles',
    category: WidgetCategory.system,
    tagline: 'Torch, connections, storage and battery',
    icon: Icons.toggle_on,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; tiles open Android settings',
  ),
  WidgetDesign(
    id: 'habit_streak',
    name: 'Habit Streak',
    category: WidgetCategory.wellbeing,
    tagline: 'Streak ring, one-tap check-in',
    icon: Icons.local_fire_department,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'world_clock',
    name: 'World Clock',
    category: WidgetCategory.clock,
    tagline: 'Cities with day/night cues',
    icon: Icons.public,
    sizes: ['4x2', '4x4', '2x2'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'pomodoro',
    name: 'Pomodoro Focus Timer',
    category: WidgetCategory.productivity,
    tagline: 'Focus ring, start from the widget',
    icon: Icons.timer,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; it does not post notifications',
  ),
  WidgetDesign(
    id: 'now_playing',
    name: 'Now Playing',
    category: WidgetCategory.media,
    tagline: 'The song playing, with controls',
    icon: Icons.music_note,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'Notification access, only if you connect device music',
  ),
  WidgetDesign(
    id: 'favourite_contacts',
    name: 'Favourite Contacts',
    category: WidgetCategory.glance,
    tagline: 'Call or message in a tap',
    icon: Icons.people,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; you choose each contact',
  ),
  WidgetDesign(
    id: 'app_shortcuts',
    name: 'App Shortcuts',
    category: WidgetCategory.system,
    tagline: 'Customisable app tiles',
    icon: Icons.apps,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; you choose the apps',
  ),
  WidgetDesign(
    id: 'expense_snapshot',
    name: 'Expense Snapshot',
    category: WidgetCategory.wellbeing,
    tagline: 'Today and this week, stored locally',
    icon: Icons.payments,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'steps_activity',
    name: 'Steps & Activity',
    category: WidgetCategory.wellbeing,
    tagline: 'Step ring and active minutes',
    icon: Icons.directions_walk,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'Physical activity, only if you connect steps',
  ),
  WidgetDesign(
    id: 'sun_moon',
    name: 'Sun & Moon',
    category: WidgetCategory.glance,
    tagline: 'Sunrise arc and moon phase',
    icon: Icons.nights_stay,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'Location, only if you use it instead of a city',
  ),
  WidgetDesign(
    id: 'search_bar',
    name: 'Search Bar',
    category: WidgetCategory.system,
    tagline: 'Find apps or search the web',
    icon: Icons.search,
    sizes: ['4x2'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'photo_slideshow',
    name: 'Photo Slideshow',
    category: WidgetCategory.media,
    tagline: 'Rotating photos in M3E shapes',
    icon: Icons.slideshow,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; you choose the photos',
  ),
  WidgetDesign(
    id: 'water_tracker',
    name: 'Water Tracker',
    category: WidgetCategory.wellbeing,
    tagline: 'Count your glasses in a tap',
    icon: Icons.water_drop,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'year_progress',
    name: 'Year Progress',
    category: WidgetCategory.clock,
    tagline: 'How much of the year has gone',
    icon: Icons.donut_large,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
  ),
  WidgetDesign(
    id: 'agenda',
    name: 'Agenda',
    category: WidgetCategory.productivity,
    tagline: 'Your next calendar events in a list',
    icon: Icons.event_note,
    sizes: ['4x2', '4x4', '2x2'],
    permissions: 'Calendar, only if you connect your events',
  ),
];

WidgetDesign widgetById(String id) => kWidgetCatalog.firstWhere(
  (w) => w.id == id,
  orElse: () => kWidgetCatalog.first,
);
