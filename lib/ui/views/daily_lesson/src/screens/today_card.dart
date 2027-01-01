import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../content.dart';
import '../models.dart';
import '../progress.dart';
import '../theme.dart';
import 'daily_lesson_page.dart';
import 'previous_lessons_page.dart';
import 'mountain_view.dart';

/// The purple "Today's lesson" card for the top of the home page.
/// Put it above the existing course cards:  `const TodayLessonCard()`.
/// It shows today's lesson, or "Done for today" with tomorrow's lesson locked.
class TodayLessonCard extends StatefulWidget {
  const TodayLessonCard({super.key, this.onProgressChanged});
  final VoidCallback? onProgressChanged;
  @override
  State<TodayLessonCard> createState() => _TodayLessonCardState();
}

class _TodayLessonCardState extends State<TodayLessonCard> with WidgetsBindingObserver {
  Course? course;
  DailyProgress? progress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // when the app comes back after midnight, tomorrow's lesson opens by itself
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    try {
      // 1. Render immediately from local SharedPreferences + cache (0ms network wait)
      final localP = await DailyProgress.loadLocal();
      final quickCourse = await Content.singleDayCourse(localP.lessonDay);
      if (mounted) {
        setState(() {
          course = quickCourse;
          progress = localP;
        });
      }

      // 2. Sync progress & full 90-day cache in background
      final remoteP = await DailyProgress.load();
      final fullCourse = await Content.course();
      if (mounted) {
        setState(() {
          course = fullCourse;
          progress = remoteP;
        });
      }
    } catch (e, st) {
      debugPrint('[TodayLessonCard] load error: $e\n$st');
    }
  }

  Future<void> _open() => _openDay(progress!.lessonDay);

  /// Opens a day. Earlier days (and today's again) are replays: finishing them never changes progress.
  Future<void> _openDay(int n) async {
    final c = course!, p = progress!;
    final replay = n <= p.lastDay;
    final replayKind = replay ? (n == p.lessonDay && p.doneToday ? 'same_day' : 'earlier_day') : null;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DailyLessonPage(course: c, day: c.day(n), replay: replay, replayKind: replayKind)));
    await _load();
    widget.onProgressChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = course, p = progress;
    if (c == null || p == null) {
      return Container(
        height: 220,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFA8339B), Color(0xFF8E2483), Color(0xFF6A1B7A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: Color(0xFFFAD269),
            strokeWidth: 2.5,
          ),
        ),
      );
    }
    final d = c.day(p.lessonDay), done = p.doneToday, t = c.text;
    final next = done && d.day < 90 ? c.day(d.day + 1) : null;
    final label = d.isReview ? 'Review day' : d.kind == DayKind.summit ? 'Top of the mountain' : t.get('home_card_title').en;
    final steps = d.steps;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFA8339B), Color(0xFF8E2483), Color(0xFF6A1B7A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [BoxShadow(color: Color(0xFF57134F), offset: Offset(0, 6))],
        ),
        child: Stack(children: [
          if (!done) Positioned(right: -8, top: -6, child: Yimi(p.lastDay == 0 ? 'hello' : 'learning', width: 108, halo: true)),
          if (done)
            Positioned(
              right: 0, top: 0,
              child: Container(
                  width: 62, height: 62,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded, color: Y.okBorder, size: 36)),
            ),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // the header keeps clear of Yimi (right) and is at least as tall as him, so the steps below never overlap him
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 122),
              child: Padding(
                padding: const EdgeInsets.only(right: 112),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(done ? '$label · Done' : '$label · ${d.minutes} min',
                      style: const TextStyle(fontFamily: Y.en, fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFF7D4F1))),
                  const SizedBox(height: 2),
                  Text(done ? 'Done for today!' : d.title,
                      style: const TextStyle(fontFamily: Y.en, fontSize: 25, fontWeight: FontWeight.w900, color: Colors.white, height: 1.15)),
                  Text(d.titleAm, style: const TextStyle(fontFamily: Y.am, fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFFF1CDEB))),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              for (final s in steps)
                Expanded(
                  child: Column(children: [
                    done
                        ? Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                            child: const Icon(Icons.check_rounded, color: Y.okBorder, size: 20))
                        : SvgPicture.asset(DailyLessonConfig.icon(s), width: 40, height: 40),
                    const SizedBox(height: 6),
                    Text(t.step(s).en, style: const TextStyle(fontFamily: Y.en, fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFFF7E4F4))),
                  ]),
                ),
            ]),
            const SizedBox(height: 16),
            if (!done) YButton.yellow(p.lastDay == 0 ? 'Start your first lesson' : 'Start', icon: Icons.play_arrow_rounded, onTap: _open),
            // Tomorrow: a quiet see-through note (not a button), so it can't be mistaken for one
            if (done)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withOpacity(.35), width: 1.5),
                ),
                child: Row(children: [
                  Container(
                      width: 36, height: 36,
                      decoration: BoxDecoration(color: Colors.white.withOpacity(.18), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.lock_rounded, color: Colors.white, size: 18)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(next == null ? 'You finished every lesson so far!' : 'Tomorrow: ${next.title}', style: Y.body.copyWith(fontSize: 14.5, color: Colors.white)),
                      if (next != null) Text(t.get('locked').en, style: Y.sub.copyWith(fontSize: 13, color: const Color(0xFFF1D9EE))),
                      if (next != null) Text(t.get('locked').am, style: Y.amSub.copyWith(fontSize: 12, color: const Color(0xFFF1D9EE))),
                    ]),
                  ),
                ]),
              ),
            // Repeat today + Earlier (opens Previous lessons: every day, later ones locked)
            if (done) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: _SplitButton(
                    icon: Icons.replay_rounded,
                    label: t.get('repeat_short').en,
                    onTap: _open,
                    filled: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SplitButton(
                    icon: Icons.history_rounded,
                    label: t.get('earlier').en,
                    filled: false,
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PreviousLessonsPage(course: c, progress: p)));
                      _load();
                    },
                  ),
                ),
              ]),
            ],
          ]),
        ]),
      ),
    ]);
  }
}

/// One half of the "Repeat today | Earlier" row on the finished card.
class _SplitButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  const _SplitButton({required this.icon, required this.label, required this.onTap, required this.filled});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: filled ? Y.yellow : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: filled ? null : Border.all(color: Colors.white.withOpacity(.6), width: 2),
              boxShadow: filled ? const [BoxShadow(color: Y.yellowDark, offset: Offset(0, 4))] : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 19, color: filled ? Y.ink : Colors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: Y.en, fontSize: 14.5, fontWeight: FontWeight.w900, color: filled ? Y.ink : Colors.white)),
              ),
            ]),
          ),
        ),
      );
}
