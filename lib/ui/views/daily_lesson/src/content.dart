import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/api_service.dart';
import 'models.dart';

/// Where things live. Change [audioBaseUrl] to the folder on your server that holds the MP3s
/// (the same way lesson videos are hosted). lessons.json and timings.json ship inside the app.
class DailyLessonConfig {
  static String audioBaseUrl = 'https://YOUR-SERVER/daily-lesson/audio/';
  static const lessonsAsset = 'assets/daily_lesson/content/lessons.json';
  static const timingsAsset = 'assets/daily_lesson/content/timings.json';
  static String picture(String name) => 'assets/daily_lesson/pictures/$name.svg';
  /// The day's topic picture (Habesha where it fits).
  static String art(String name) => 'assets/daily_lesson/art/$name.svg';
  /// Illustrated step icons: learn, practice, match, fix, chat, talk.
  static String icon(String step) => 'assets/daily_lesson/icons/$step.svg';
  static String yimi(String pose) => 'assets/daily_lesson/yimi/$pose.svg';
  static const mountainSvg = 'assets/daily_lesson/mountain/mountain.svg';
  static const rightSound = 'assets/daily_lesson/sounds/right.mp3';
  static const wrongSound = 'assets/daily_lesson/sounds/wrong.mp3';
  static const mountainSteps = 'assets/daily_lesson/mountain/mountain_steps.json';
}

/// Loads the course once and keeps it in memory.
class Content {
  static Course? _course;
  static Map<String, Timing>? _timings;
  static List<List<double>>? _steps;
  static List<double>? _viewBox;

  static const _kCourseCache = 'yimaru_daily_course_days_cache';

  static Future<Course> _buildCourse(List<Map<String, dynamic>> days) async {
    final meta = jsonDecode(
      await rootBundle.loadString('assets/daily_lesson/content/course_meta.json'),
    ) as Map<String, dynamic>;
    return Course.fromJson({
      'course': meta['course'] ?? 'Yimaru 90-day speaking course',
      'ui_text': meta['ui_text'] ?? <String, dynamic>{},
      'mountains': meta['mountains'] ?? <dynamic>[],
      'days': days,
    });
  }

  static Future<List<Map<String, dynamic>>> _fetchAndCacheDays(
    SharedPreferences prefs,
  ) async {
    final rows = await locator<ApiService>().getDailyLessons();
    final days = <Map<String, dynamic>>[];
    for (final row in rows) {
      final content = row['content'];
      if (content is Map) {
        days.add(Map<String, dynamic>.from(content));
      } else if (content is String && content.isNotEmpty) {
        final jsonStr = content.trimLeft().startsWith('{')
            ? content
            : utf8.decode(base64Decode(content));
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) {
          days.add(Map<String, dynamic>.from(decoded));
        }
      }
    }
    if (days.isNotEmpty) {
      await prefs.setString(_kCourseCache, jsonEncode(days));
    }
    return days;
  }

  static Future<Course> singleDayCourse(int dayNumber) async {
    if (_course != null) return _course!;
    final row = await locator<ApiService>().getDailyLesson(dayNumber);
    final days = <Map<String, dynamic>>[];
    if (row != null) {
      final content = row['content'];
      if (content is Map) {
        days.add(Map<String, dynamic>.from(content));
      } else if (content is String && content.isNotEmpty) {
        final jsonStr = content.trimLeft().startsWith('{')
            ? content
            : utf8.decode(base64Decode(content));
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) {
          days.add(Map<String, dynamic>.from(decoded));
        }
      }
    }
    return _buildCourse(days);
  }

  static Future<Course> course() async {
    if (_course != null) return _course!;
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_kCourseCache);
    if (cached != null && cached.isNotEmpty) {
      final decoded = (jsonDecode(cached) as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      _course = await _buildCourse(decoded);
      // Refresh in background so new days/edits appear on next load
      _fetchAndCacheDays(prefs).then((fresh) async {
        if (fresh.isNotEmpty) {
          _course = await _buildCourse(fresh);
        }
      }).catchError((_) {});
      return _course!;
    }
    final days = await _fetchAndCacheDays(prefs);
    _course = await _buildCourse(days);
    return _course!;
  }

  static Future<Map<String, Timing>> timings() async {
    if (_timings == null) {
      final raw = jsonDecode(await rootBundle.loadString(DailyLessonConfig.timingsAsset)) as Map<String, dynamic>;
      _timings = raw.map((k, v) => MapEntry(k, Timing.fromJson(v)));
    }
    return _timings!;
  }

  /// Where the 30 steps sit on the mountain picture, in the picture's own units (see [mountainViewBox]).
  static Future<List<List<double>>> mountainSteps() async {
    if (_steps == null) {
      final j = jsonDecode(await rootBundle.loadString(DailyLessonConfig.mountainSteps));
      _steps = (j['steps'] as List).map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()]).toList();
      _viewBox = (j['viewBox'] as List).map((v) => (v as num).toDouble()).toList();
      _path = (j['path'] as List).map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()]).toList();
      _stepAt = (j['step_at'] as List).map((v) => v as int).toList();
    }
    return _steps!;
  }

  static List<List<double>>? _path;
  static List<int>? _stepAt;

  /// The trail's points (picture units). The walked part for step n is path[0 .. stepAt[n - 1]].
  /// Call [mountainSteps] first.
  static List<List<double>> get mountainPath => _path ?? const [];
  static List<int> get mountainStepAt => _stepAt ?? const [];

  static List<double> get mountainViewBox => _viewBox ?? const [390, 560];
}
