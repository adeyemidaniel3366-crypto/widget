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

/// One widget design in the gallery. [nativeReady] is true only when a
/// native Glance implementation ships and can actually be pinned;
/// the rest are gallery/editor previews until their phase lands.
class WidgetDesign {
  const WidgetDesign({
    required this.id,
    required this.name,
    required this.category,
    required this.tagline,
    required this.icon,
    required this.sizes,
    required this.permissions,
    required this.nativeReady,
    this.androidReceiver,
  });

  final String id;
  final String name;
  final WidgetCategory category;
  final String tagline;
  final IconData icon;
  final List<String> sizes;

  /// Human-readable permission note, requested only when needed.
  final String permissions;
  final bool nativeReady;

  /// Fully-qualified Android receiver class for home_widget pinning.
  final String? androidReceiver;
}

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
};

const List<WidgetDesign> kWidgetCatalog = [
  WidgetDesign(
    id: 'stacked_clock',
    name: 'Stacked Clock',
    category: WidgetCategory.clock,
    tagline: 'Hour over minutes, huge numerals',
    icon: Icons.schedule,
    sizes: ['2x2', '4x2'],
    permissions: 'None',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'today_glance',
    name: 'Today Glance',
    category: WidgetCategory.glance,
    tagline: 'Date, next event and temperature',
    icon: Icons.today,
    sizes: ['4x2', '2x2'],
    permissions: 'Calendar and location, only if you connect them',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'month_calendar',
    name: 'Month Calendar',
    category: WidgetCategory.clock,
    tagline: 'Month grid and agenda',
    icon: Icons.calendar_month,
    sizes: ['4x4', '4x2', '2x2'],
    permissions: 'Calendar, only if you connect your events',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'weather_now',
    name: 'Weather Now',
    category: WidgetCategory.glance,
    tagline: 'Temperature hero, hourly strip',
    icon: Icons.wb_sunny,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'Location, only if you use it instead of a city',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'battery_ring',
    name: 'Battery Ring',
    category: WidgetCategory.system,
    tagline: 'Expressive ring, charging state',
    icon: Icons.battery_charging_full,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.BatteryRingWidgetReceiver',
  ),
  WidgetDesign(
    id: 'tasks',
    name: 'Tasks',
    category: WidgetCategory.productivity,
    tagline: 'Checklist you can tick off in place',
    icon: Icons.checklist,
    sizes: ['4x2', '4x4', '2x2'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.TasksWidgetReceiver',
  ),
  WidgetDesign(
    id: 'pinned_note',
    name: 'Pinned Note',
    category: WidgetCategory.productivity,
    tagline: 'One sticky note, quick capture',
    icon: Icons.sticky_note_2,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.PinnedNoteWidgetReceiver',
  ),
  WidgetDesign(
    id: 'daily_quote',
    name: 'Daily Quote',
    category: WidgetCategory.glance,
    tagline: 'A typographic card a day',
    icon: Icons.format_quote,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.DailyQuoteWidgetReceiver',
  ),
  WidgetDesign(
    id: 'photo_frame',
    name: 'Photo Frame',
    category: WidgetCategory.media,
    tagline: 'Expressive shape crops',
    icon: Icons.photo_library,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; you choose the photo',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'countdown',
    name: 'Countdown',
    category: WidgetCategory.clock,
    tagline: 'Days left, ring or dot grid',
    icon: Icons.hourglass_bottom,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.CountdownWidgetReceiver',
  ),
  WidgetDesign(
    id: 'quick_toggles',
    name: 'Quick Toggles',
    category: WidgetCategory.system,
    tagline: 'Live switches, storage and battery',
    icon: Icons.toggle_on,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None; tiles open Android settings',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'habit_streak',
    name: 'Habit Streak',
    category: WidgetCategory.wellbeing,
    tagline: 'Streak ring, one-tap check-in',
    icon: Icons.local_fire_department,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: true,
    androidReceiver: 'com.example.widget.HabitStreakWidgetReceiver',
  ),
  WidgetDesign(
    id: 'world_clock',
    name: 'World Clock',
    category: WidgetCategory.clock,
    tagline: 'Cities with day/night cues',
    icon: Icons.public,
    sizes: ['4x2', '4x4', '2x2'],
    permissions: 'None',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'pomodoro',
    name: 'Pomodoro Focus Timer',
    category: WidgetCategory.productivity,
    tagline: 'Focus ring, start from the widget',
    icon: Icons.timer,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; the in-app timer does not post notifications',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'now_playing',
    name: 'Now Playing',
    category: WidgetCategory.media,
    tagline: 'Tracklist preview with playback controls',
    icon: Icons.music_note,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'Notification access, only if you connect device music',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'favourite_contacts',
    name: 'Favourite Contacts',
    category: WidgetCategory.glance,
    tagline: 'Contact cards with copy-to-clipboard',
    icon: Icons.people,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; you choose each contact',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'app_shortcuts',
    name: 'App Shortcuts',
    category: WidgetCategory.system,
    tagline: 'Customisable app tiles',
    icon: Icons.apps,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; you choose the apps',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'expense_snapshot',
    name: 'Expense Snapshot',
    category: WidgetCategory.wellbeing,
    tagline: 'Today and this week, stored locally',
    icon: Icons.payments,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'steps_activity',
    name: 'Steps & Activity',
    category: WidgetCategory.wellbeing,
    tagline: 'Step ring and active minutes',
    icon: Icons.directions_walk,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'Physical activity, only if you connect steps',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'sun_moon',
    name: 'Sun & Moon',
    category: WidgetCategory.glance,
    tagline: 'Sunrise arc and moon phase',
    icon: Icons.nights_stay,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'Location, only if you use it instead of a city',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'search_bar',
    name: 'Search Bar',
    category: WidgetCategory.system,
    tagline: 'Search widgets and jump to edit',
    icon: Icons.search,
    sizes: ['4x2', '2x2', '4x4'],
    permissions: 'None',
    nativeReady: false,
  ),
  WidgetDesign(
    id: 'photo_slideshow',
    name: 'Photo Slideshow',
    category: WidgetCategory.media,
    tagline: 'Rotating photos in M3E shapes',
    icon: Icons.slideshow,
    sizes: ['2x2', '4x2', '4x4'],
    permissions: 'None; you choose the photos',
    nativeReady: false,
  ),
];

WidgetDesign widgetById(String id) => kWidgetCatalog.firstWhere(
  (w) => w.id == id,
  orElse: () => kWidgetCatalog.first,
);
