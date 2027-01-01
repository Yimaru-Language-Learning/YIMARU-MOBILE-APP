import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../content.dart';
import '../models.dart';
import '../progress.dart';
import '../theme.dart';
import 'daily_lesson_page.dart';

/// Previous lessons: its own page with every day of the course, opened from "Earlier" on the finished card.
///
/// APP RULE:
/// - days already done open again (the intro says progress stays the same; finishing changes nothing)
/// - today is marked
/// - later days are shown locked and can't be opened
/// - grouped by mountain; it opens scrolled to today; the back button returns to the home screen
class PreviousLessonsPage extends StatefulWidget {
  final Course course;
  final DailyProgress progress;
  const PreviousLessonsPage({super.key, required this.course, required this.progress});
  @override
  State<PreviousLessonsPage> createState() => _PreviousLessonsPageState();
}

class _PreviousLessonsPageState extends State<PreviousLessonsPage> {
  static const _rowH = 72.0; // row height + gap, used to open the list on today
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    final today = widget.progress.lessonDay;
    final m = widget.course.day(today).mountain;
    // rough position of today's row: rows before it + one heading per mountain
    _scroll = ScrollController(initialScrollOffset: ((today - 1) * _rowH + (m - 1) * 44 - 200).clamp(0, double.infinity));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.course, p = widget.progress, t = c.text;
    final today = p.lessonDay, last = p.lastDay;
    final rows = <Widget>[];
    for (final m in c.mountains) {
      final days = c.days.where((d) => d.mountain == m.number).toList();
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(m.title, style: const TextStyle(fontFamily: Y.en, fontSize: 14, fontWeight: FontWeight.w900, color: Y.purpleDark)),
          const SizedBox(width: 6),
          Flexible(child: Text(m.titleAm, overflow: TextOverflow.ellipsis, style: Y.amSub.copyWith(fontSize: 12))),
        ]),
      ));
      for (final d in days) {
        rows.add(_row(context, d, isToday: d.day == today, done: d.day <= last, doneToday: p.doneToday));
      }
    }
    return Scaffold(
      backgroundColor: Y.bg,
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // header: back button + title (it stays put; only the list scrolls)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(children: [
              Semantics(
                button: true,
                label: 'Back',
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Y.line, offset: Offset(0, 2))]),
                    child: const Icon(Icons.chevron_left_rounded, color: Y.mute),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.get('past_days').en, style: Y.h2.copyWith(fontSize: 19)),
                  Text(t.get('past_days').am, style: Y.amSub.copyWith(fontSize: 12.5)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: rows),
          ),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, Day d, {required bool isToday, required bool done, required bool doneToday}) {
    const locked = false; // TEMP: unlock all days for testing
    final row = Container(
      height: _rowH - 8,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
      decoration: BoxDecoration(
        color: locked ? const Color(0xFFF4EFF6) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: isToday ? Border.all(color: Y.yellow, width: 2.5) : null,
        boxShadow: locked ? null : [BoxShadow(color: isToday ? Y.yellowDark : Y.line, offset: const Offset(0, 3))],
      ),
      child: Row(children: [
        Opacity(
          opacity: locked ? .45 : 1,
          child: SvgPicture.asset(DailyLessonConfig.art(d.art), width: 48, height: 48),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              Text('Day ${d.day}', style: TextStyle(fontFamily: Y.en, fontSize: 14, fontWeight: FontWeight.w900, color: locked ? Y.mute : Y.ink)),
              if (isToday) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                  decoration: BoxDecoration(color: Y.yellow, borderRadius: BorderRadius.circular(99)),
                  child: Text(doneToday ? 'Today · done' : 'Today', style: const TextStyle(fontFamily: Y.en, fontSize: 10.5, fontWeight: FontWeight.w900, color: Y.ink)),
                ),
              ],
            ]),
            Text(d.isReview ? 'Review: practice and one talk again' : d.title,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: Y.en, fontSize: 12.5, fontWeight: FontWeight.w700, color: locked ? Y.mute.withOpacity(.7) : Y.mute)),
          ]),
        ),
        if (locked)
          const Icon(Icons.lock_outline_rounded, size: 18, color: Y.mute)
        else if (done)
          Container(
            width: 26, height: 26,
            decoration: const BoxDecoration(color: Y.ok, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 15, color: Color(0xFF13704F)),
          )
        else
          const Icon(Icons.chevron_right_rounded, color: Y.mute),
      ]),
    );
    if (locked) return Semantics(label: 'Day ${d.day}: ${d.title} (locked)', child: row);
    return Semantics(
      button: true,
      label: 'Day ${d.day}: ${d.title}',
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            // earlier days and today's again are replays: finishing them never changes progress
            builder: (_) => DailyLessonPage(
                  course: widget.course,
                  day: d,
                  replay: done,
                  replayKind: done ? (isToday ? 'same_day' : 'earlier_day') : null,
                ))),
        child: row,
      ),
    );
  }
}
