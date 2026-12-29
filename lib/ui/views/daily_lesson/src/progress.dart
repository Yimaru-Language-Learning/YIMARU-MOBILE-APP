import 'package:shared_preferences/shared_preferences.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/daily_lesson_service.dart';

/// One lesson opens per calendar day.
///
/// * lastDay       = the last day number the learner finished (0 at the start)
/// * lastDoneDate  = the phone's local date when it was finished (yyyy-mm-dd)
///
/// Today's lesson is lastDay + 1, unless a lesson was already finished today: then the home card
/// shows "Done for today" and tomorrow's lesson stays locked until midnight.
/// Missing a day never resets anything: the next lesson simply waits for the learner.
/// (If accounts sync progress on your server, store these two values there instead.)
class DailyProgress {
  static const _kDay = 'yimaru_daily_last_day';
  static const _kDate = 'yimaru_daily_last_date';
  static const _kSeenMountain = 'yimaru_daily_seen_mountain_help';

  final int lastDay;
  final String? lastDoneDate;
  final bool seenMountainHelp;
  const DailyProgress(this.lastDay, this.lastDoneDate, this.seenMountainHelp);

  static String today([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  bool get doneToday => lastDoneDate == today();

  /// The day to show on the home card (1..90).
  int get lessonDay => (doneToday ? lastDay : lastDay + 1).clamp(1, 90);

  /// Steps climbed on the current mountain (0..30), for the chip on the home page.
  int get stepsClimbed {
    if (lastDay == 0) return 0;
    final s = (lastDay - 1) % 30 + 1;
    // after finishing day 30 the next mountain starts at 0 the next day
    return (s == 30 && !doneToday) ? 0 : s;
  }

  int get mountain => ((doneToday ? lastDay : lastDay + 1).clamp(1, 90) + 29) ~/ 30;

  static Future<DailyProgress> loadLocal() async {
    final p = await SharedPreferences.getInstance();
    return DailyProgress(
      p.getInt(_kDay) ?? 0,
      p.getString(_kDate),
      p.getBool(_kSeenMountain) ?? false,
    );
  }

  static Future<DailyProgress> load() async {
    final p = await SharedPreferences.getInstance();
    final seen = p.getBool(_kSeenMountain) ?? false;
    final localDay = p.getInt(_kDay) ?? 0;
    final localDate = p.getString(_kDate);
    try {
      final remote = await locator<DailyLessonService>().getProgress();
      await p.setInt(_kDay, remote.lastDay);
      if (remote.lastDoneDate != null) {
        await p.setString(_kDate, remote.lastDoneDate!);
      } else {
        await p.remove(_kDate);
      }
      return DailyProgress(remote.lastDay, remote.lastDoneDate, seen);
    } catch (_) {}
    return DailyProgress(localDay, localDate, seen);
  }

  /// Call the moment the Talk step is finished.
  static Future<DailyProgress> finish(int day) async {
    final p = await SharedPreferences.getInstance();
    final last = p.getInt(_kDay) ?? 0;
    final seen = p.getBool(_kSeenMountain) ?? false;
    // repeating today's lesson or an earlier day changes nothing (it must not lock tomorrow's lesson either)
    if (day <= last) return DailyProgress(last, p.getString(_kDate), seen);
    final todayStr = today();
    await p.setInt(_kDay, day);
    await p.setString(_kDate, todayStr);
    try {
      await locator<DailyLessonService>().completeDay(
        day: day,
        currentStreak: last,
      );
    } catch (_) {}
    return DailyProgress(day, todayStr, seen);
  }

  static Future<void> markMountainHelpSeen() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSeenMountain, true);
  }
}
