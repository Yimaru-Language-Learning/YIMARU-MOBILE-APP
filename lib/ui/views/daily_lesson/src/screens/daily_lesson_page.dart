import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../audio.dart';
import '../content.dart';
import '../lesson_controller.dart';
import '../models.dart';
import '../theme.dart';
import 'mountain_view.dart';

/// The daily lesson page, opened from the Today's lesson card. One page, one controller;
/// the screen shown follows controller.step (intro → learn → cheer → practice → cheer → talk → done → mountain).
class DailyLessonPage extends StatefulWidget {
  final Course course;
  final Day day;
  /// true when an earlier day (or today's again) is opened: the intro says progress stays the same
  final bool replay;
  /// 'same_day' when repeating today's lesson, 'earlier_day' when opening a past day
  final String? replayKind;
  const DailyLessonPage({super.key, required this.course, required this.day, this.replay = false, this.replayKind});

  @override
  State<DailyLessonPage> createState() => _DailyLessonPageState();
}

class _DailyLessonPageState extends State<DailyLessonPage> {
  late final LessonAudio audio = LessonAudio();
  LessonController? c;

  @override
  void initState() {
    super.initState();
    audio.init().then((_) {
      if (!mounted) return;
      setState(() => c = LessonController(
            course: widget.course,
            day: widget.day,
            audio: audio,
            isReplay: widget.replay,
            replayKind: widget.replayKind,
          ));
    });
  }

  @override
  void dispose() {
    c?.dispose();
    audio.dispose();
    super.dispose();
  }

  Future<void> _confirmLeave() async {
    await audio.stop();
    if (!mounted) return;
    final leave = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Y.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Yimi('oops', width: 110),
          const SizedBox(height: 8),
          Text('Leave this lesson?', style: Y.h2),
          const SizedBox(height: 4),
          Text("You'll start it again from the beginning.", style: Y.sub, textAlign: TextAlign.center),
          Text('ትምህርቱን ከመጀመሪያው እንደገና ይጀምራሉ።', style: Y.amSub, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          YButton('Keep going', onTap: () => Navigator.pop(ctx, false)),
          const SizedBox(height: 10),
          YButton.outline('Leave', onTap: () => Navigator.pop(ctx, true)),
        ]),
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ctl = c;
    return Scaffold(
      backgroundColor: Y.bg,
      body: SafeArea(
        child: ctl == null
            ? const Center(child: CircularProgressIndicator(color: Y.purple))
            : AnimatedBuilder(
                animation: ctl,
                builder: (_, __) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: KeyedSubtree(key: ValueKey('${ctl.step}-${ctl.phraseIndex}-${ctl.questionIndex}-${ctl.fixIndex}-${ctl.round}'), child: _screen(ctl)),
                ),
              ),
      ),
    );
  }

  Widget _screen(LessonController c) {
    switch (c.step) {
      case LessonStep.intro:
        return _Intro(c, replay: widget.replay, onClose: () => Navigator.of(context).pop());
      case LessonStep.learn:
        return _Learn(c, onClose: _confirmLeave);
      case LessonStep.cheerLearn:
        return _Cheer('yay', '${c.day.phrases.length} new phrases!', "Now let's see if you remember them.", 'አሁን ያስታውሷቸው እንደሆነ እንይ።',
            c.day.activity == null ? 'Start practice' : 'Next: ${c.course.text.activity(c.day.activityType, 'title').en}', c.startStep2);
      case LessonStep.practice:
        return _Practice(c, onClose: _confirmLeave);
      case LessonStep.match:
        return _Match(c, onClose: _confirmLeave);
      case LessonStep.fix:
        return _Fix(c, onClose: _confirmLeave);
      case LessonStep.chat:
        return _Chat(c, onClose: _confirmLeave);
      case LessonStep.cheerPractice:
        // APP RULE: one score everywhere = right the first time, out of the real number of questions
        // (missed practice questions that came back are not counted again; they are mentioned on their own)
        final again = c.day.activity == null ? c.questions.length - c.firstTryTotal : 0;
        return _Cheer(c.scoreRight == c.scoreTotal ? 'streak' : 'yay', '${c.scoreRight} of ${c.scoreTotal} right the first time',
            again > 0 ? 'And you got $again more right on the second try. Now use the phrases in a real conversation.' : 'Now use the phrases in a real conversation.',
            again > 0 ? 'በሁለተኛው ሙከራ ደግሞ $again ተጨማሪ በትክክል መልሰዋል። አሁን ሐረጎቹን በእውነተኛ ውይይት ይጠቀሙ።' : 'አሁን ሐረጎቹን በእውነተኛ ውይይት ይጠቀሙ።',
            'Start talking', c.startTalk);
      case LessonStep.talk:
        return _Talk(c, onClose: _confirmLeave);
      case LessonStep.done:
        return _Done(c);
      case LessonStep.mountain:
        return MountainView(
            course: c.course, day: c.day.day, justClimbed: true, onBack: () => Navigator.of(context).pop(), onRepeat: () {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DailyLessonPage(course: c.course, day: c.day, replay: true, replayKind: 'same_day')));
        });
    }
  }
}

/// English list: "Selam", "Selam and Dawit", "Mr. Robel, Grace, and Peter" (American comma before "and").
String _listEn(List<String> a) => a.length < 3 ? a.join(' and ') : '${a.sublist(0, a.length - 1).join(', ')}, and ${a.last}';

/// Amharic list with ከ ("with") before each name: "ከሰላም", "ከአቶ ሮቤል፣ ከግሬስ እና ከፒተር".
String _withAm(List<String> a) {
  final b = a.map((n) => 'ከ$n').toList();
  return b.length < 2 ? (b.isEmpty ? '' : b.first) : '${b.sublist(0, b.length - 1).join('፣ ')} እና ${b.last}';
}

List<String> _steps(LessonController c) => c.day.steps.map((k) => c.course.text.step(k).en).toList();
int _stepIndex(LessonController c, String k) => c.day.steps.indexOf(k);

/// Size factor from the screen height: 1.0 on a 844-pt-tall phone, down to 0.76 on small phones,
/// so pictures, gaps and fonts shrink instead of the page scrolling.
double _k(BuildContext context) => (MediaQuery.of(context).size.height / 844).clamp(.76, 1.0);

/// Every lesson screen: [top] (header + title) at the top, [body] centred in the space left, [foot] at the bottom.
/// The body only scrolls as a last resort on very small phones; on normal phones everything fits.
Widget _page(BuildContext context, {List<Widget> top = const [], required List<Widget> body, Widget? foot}) {
  final k = _k(context);
  final gap = 14.0 * k;
  return Padding(
    padding: EdgeInsets.fromLTRB(18, 14 * k, 18, 16 * k),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < top.length; i++) ...[if (i > 0) SizedBox(height: gap * .8), top[i]],
      if (top.isNotEmpty) SizedBox(height: gap),
      Expanded(
        child: LayoutBuilder(
          builder: (ctx, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < body.length; i++) ...[if (i > 0) SizedBox(height: gap * .85), body[i]],
              ]),
            ),
          ),
        ),
      ),
      if (foot != null) ...[
        SizedBox(height: gap * .7),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: foot,
        ),
      ],
    ]),
  );
}

// ------------------------------------------------------------------ intro
class _Intro extends StatelessWidget {
  final LessonController c;
  final bool replay;
  final VoidCallback onClose;
  const _Intro(this.c, {required this.onClose, this.replay = false});

  static const _tints = [Color(0xFFF6E6F4), Color(0xFFE2F4EE), Color(0xFFFFEBDD)];

  @override
  Widget build(BuildContext context) {
    final d = c.day, k = _k(context);
    final people = d.speakers.entries.where((e) => e.key != 'learner').toList();
    final nq = c.firstTryTotal, t = c.course.text, act = d.activityType;
    // step 2's line on its tile: "5 questions", "A quick game", "Find 5 mistakes", "A short text chat"
    Bilingual actLine;
    if (act == 'practice') {
      final b = t.activity('practice', 'tile');
      actLine = Bilingual(b.en.replaceAll('{n}', '$nq'), b.am.replaceAll('{n}', '$nq'));
    } else if (act == 'fix') {
      final b = t.activity('fix', 'tile'), n = d.activity!.items.length;
      actLine = Bilingual(b.en.replaceAll('{n}', '$n'), b.am.replaceAll('{n}', '$n'));
    } else if (act == 'chat') {
      final b = t.activity('chat', 'tile');
      final who = d.activity!.speakers.entries.where((e) => e.key != 'learner').map((e) => e.value).toList();
      actLine = Bilingual(b.en.replaceAll('{name}', _listEn(who.map((s) => s.name).toList())), b.am.replaceAll('{name}', _withAm(who.map((s) => s.nameAm).toList())));
    } else {
      actLine = t.activity(act, 'tile');
    }
    // [step key, title, English, Amharic, colour index]
    final rows = d.isReview
        ? [
            ['practice', 'Practice', '$nq questions', '$nq ጥያቄዎች', 1],
            ['talk', 'Talk', 'One talk again', 'አንድ ውይይት እንደገና', 2],
          ]
        : [
            ['learn', 'Learn', '${d.phrases.length} new phrases', '${d.phrases.length} አዲስ ሐረጎች', 0],
            [act, act == 'practice' ? 'Practice' : t.activity(act, 'title').en, actLine.en, actLine.am, 1],
            ['talk', 'Talk', 'A short talk', 'አጭር ውይይት', 2],
          ];
    final kicker = d.isReview ? 'REVIEW DAY' : d.kind == DayKind.summit ? 'TOP OF THE MOUNTAIN' : "TODAY'S LESSON";
    return _page(context,
        top: [
          Row(children: [
            IconButton(onPressed: onClose, icon: const Icon(Icons.close_rounded, color: Y.mute), tooltip: 'Back to home'),
            YChip('Day ${d.day} · ${d.minutes} min'),
          ]),
        ],
        body: [
          // the yellow card with Yimi
          Container(
            clipBehavior: Clip.antiAlias,
            constraints: BoxConstraints(minHeight: 120 * k),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFFE58A), Color(0xFFFFC94D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [BoxShadow(color: Color(0xFFE3A92A), offset: Offset(0, 5))],
            ),
            child: Stack(children: [
              // the day's topic picture (Habesha where it fits: injera, jebena, minibus, krar…)
              Positioned(right: 6, top: 0, bottom: 0, child: Center(child: SvgPicture.asset(DailyLessonConfig.art(d.art), width: 112 * k))),
              Padding(
                padding: EdgeInsets.fromLTRB(18, 16 * k, 126 * k, 16 * k),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(kicker, style: Y.label.copyWith(color: const Color(0xFF7A4A00))),
                  const SizedBox(height: 4),
                  Text(d.title, style: Y.h1.copyWith(fontSize: (d.title.length > 28 ? 21 : 25) * k)),
                  Text(d.titleAm, style: Y.amSub.copyWith(color: const Color(0xFF6B4A12))),
                ]),
              ),
            ]),
          ),
          // real numbers to keep going (or, when repeating, that progress stays the same)
          _Card(Row(children: [
            replay ? const Icon(Icons.replay_rounded, color: Y.purple) : Yimi(d.motivation.kind == 'milestone' || d.motivation.kind == 'welcome' ? 'streak' : 'yay', width: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(replay ? t.get('replay_note').en : d.motivation.en, style: Y.body.copyWith(fontSize: 13.5)),
                Text(replay ? t.get('replay_note').am : d.motivation.am, style: Y.amSub.copyWith(fontSize: 12)),
              ]),
            ),
          ])),
          if (people.isNotEmpty)
            _Card(Row(children: [
              // at most 3 faces, then "+N"
              SizedBox(
                width: 36.0 + 26 * ((people.length > 3 ? 4 : people.length) - 1),
                height: 36,
                child: Stack(children: [
                  for (var i = 0; i < people.length && i < 3; i++) Positioned(left: 26.0 * i, child: Avatar(people[i].key, people[i].value, size: 36)),
                  if (people.length > 3)
                    Positioned(
                      left: 78,
                      child: Container(
                        width: 36, height: 36,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: Y.soft, shape: BoxShape.circle),
                        child: Text('+${people.length - 3}', style: const TextStyle(fontFamily: Y.en, fontSize: 13, fontWeight: FontWeight.w900, color: Y.purple)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("Today you'll talk with ${_listEn(people.map((p) => p.value.name).toList())}"
                      "${people.length == 1 && people.first.value.role.isNotEmpty ? ', ${people.first.value.role}' : ''}.", style: Y.body.copyWith(fontSize: 14)),
                  Text('ዛሬ ${_withAm(people.map((p) => p.value.nameAm).toList())} ጋር ይነጋገራሉ።', style: Y.amSub.copyWith(fontSize: 12)),
                ]),
              ),
            ])),
          Text('TODAY: ${rows.length} STEPS · ${d.minutes} MINUTES', style: Y.label),
          // the steps as three coloured tiles in a row
          Row(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 12 * k, horizontal: 8),
                  decoration: BoxDecoration(color: _tints[rows[i][4] as int], borderRadius: BorderRadius.circular(20)),
                  child: Column(children: [
                    SvgPicture.asset(DailyLessonConfig.icon(rows[i][0] as String), width: 46 * k, height: 46 * k),
                    const SizedBox(height: 6),
                    Text(rows[i][1] as String, style: Y.body.copyWith(fontSize: 15)),
                    Text(rows[i][2] as String, textAlign: TextAlign.center, style: Y.sub.copyWith(fontSize: 12.5)),
                    Text(rows[i][3] as String, textAlign: TextAlign.center, style: Y.amSub.copyWith(fontSize: 11.5)),
                  ]),
                ),
              ),
            ],
          ]),
        ],
        foot: YButton.yellow("Let's start", icon: Icons.play_arrow_rounded, onTap: c.start));
  }
}

/// Screen title (on the page) — kept apart from the lesson area (in a tinted panel).
Widget _title(BuildContext context, IconData icon, String kicker, Color color, Bilingual title) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(kicker.toUpperCase(), overflow: TextOverflow.ellipsis, style: Y.label.copyWith(color: color, fontSize: 11.5))),
      ]),
      const SizedBox(height: 2),
      Text(title.en, style: Y.h1.copyWith(fontSize: 25 * _k(context))),
      Text(title.am, style: Y.amSub),
    ]);

Widget _panel(BuildContext context, Color color, List<Widget> children) => Container(
      padding: EdgeInsets.all(14 * _k(context)),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(28)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: 10 * _k(context)), children[i]],
      ]),
    );

const _learnPanel = Color(0xFFF1E4F5), _practicePanel = Color(0xFFE2F4EE);
const _practiceColor = Color(0xFF13816A), _talkColor = Color(0xFFC2410C);

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  const _Card(this.child, {this.padding});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding ?? EdgeInsets.all(14 * _k(context)),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Y.line, offset: Offset(0, 3))]),
        child: child,
      );
}

// ------------------------------------------------------------------ learn
class _Learn extends StatelessWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Learn(this.c, {required this.onClose});

  @override
  Widget build(BuildContext context) {
    final t = c.course.text, p = c.phrase, n = c.day.phrases.length, last = c.phraseIndex == n - 1, k = _k(context);
    return _page(context,
        top: [
          LessonHeader(steps: _steps(c), current: 0, fraction: (c.phraseIndex + 1) / n, onClose: onClose),
          _title(context, Icons.menu_book_rounded, 'Learn · ${c.day.title}', Y.purple, t.get('learn_title')),
        ],
        body: [
          _panel(context, _learnPanel, [
            _Card(Column(children: [
              if (k > .9) ...[YChip('Phrase ${c.phraseIndex + 1} of $n'), const SizedBox(height: 10)],
              Picture(p.picture, size: 124 * k),
              SizedBox(height: 10 * k),
              GestureDetector(
                onTap: () => c.playPhrase(),
                child: SpokenText(p.en,
                    word: c.audio.wordStream,
                    align: TextAlign.center,
                    style: TextStyle(fontFamily: Y.en, fontSize: 25 * k, fontWeight: FontWeight.w900, color: Y.ink, height: 1.3)),
              ),
              const SizedBox(height: 6),
              Text(p.am, textAlign: TextAlign.center, style: TextStyle(fontFamily: Y.am, fontSize: 16 * k, fontWeight: FontWeight.w600, color: Y.mute)),
              SizedBox(height: 12 * k),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _SoftButton(icon: Icons.slow_motion_video_rounded, label: 'Slower', onTap: () => c.playPhrase(slow: true)),
                const SizedBox(width: 10),
                _SoftButton(icon: Icons.volume_up_rounded, label: '', filled: true, onTap: () => c.playPhrase()),
              ]),
            ])),
            HelpBox(t.get('learn_help')),
          ]),
        ],
        foot: YButton(last ? 'Done, start practice' : 'Next phrase', icon: Icons.chevron_right_rounded, trailing: true, onTap: c.nextPhrase));
  }
}

class _SoftButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  const _SoftButton({required this.icon, required this.label, required this.onTap, this.filled = false});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label.isEmpty ? 'Play' : label,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 54 * _k(context),
            padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 20 : 16),
            decoration: BoxDecoration(
                color: filled ? Y.purple : Y.soft,
                borderRadius: BorderRadius.circular(16),
                boxShadow: filled ? const [BoxShadow(color: Y.purpleDark, offset: Offset(0, 4))] : null),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: filled ? Colors.white : Y.purple, size: 26),
              if (label.isNotEmpty) ...[const SizedBox(width: 6), Text(label, style: const TextStyle(fontFamily: Y.en, fontWeight: FontWeight.w900, color: Y.purple))],
            ]),
          ),
        ),
      );
}

// ------------------------------------------------------------------ cheer
class _Cheer extends StatelessWidget {
  final String pose, title, text, textAm, button;
  final VoidCallback onTap;
  const _Cheer(this.pose, this.title, this.text, this.textAm, this.button, this.onTap);
  @override
  Widget build(BuildContext context) => _page(context,
      body: [
        Center(child: Yimi(pose, width: 180 * _k(context))),
        Text(title, style: Y.h1.copyWith(fontSize: 30), textAlign: TextAlign.center),
        Text(text, style: Y.sub.copyWith(fontSize: 16), textAlign: TextAlign.center),
        Text(textAm, style: Y.amSub, textAlign: TextAlign.center),
      ],
      foot: YButton.yellow(button, icon: Icons.chevron_right_rounded, trailing: true, onTap: onTap));
}

// ------------------------------------------------------------------ practice
class _Practice extends StatelessWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Practice(this.c, {required this.onClose});

  @override
  Widget build(BuildContext context) {
    final q = c.question, t = c.course.text, help = t.questionHelp(q.type), k = _k(context);
    final ago = q.fromDay == null ? null : c.day.day - q.fromDay!;
    Widget? from;
    if (q.retry) {
      from = const YChip('One more try', old: true);
    } else if (ago != null && ago > 0) {
      from = YChip(c.day.isReview ? 'From day ${q.fromDay}' : (ago == 1 ? 'From yesterday' : 'From $ago days ago'), old: true);
    }
    final four = q.options.length > 3;
    final List<Widget> body;
    switch (q.type) {
      case QuestionType.listen:
        body = [
          Center(
            child: Semantics(
              button: true,
              label: 'Play the sentence again',
              child: GestureDetector(
                onTap: () => c.audio.play(q.audio),
                child: Container(
                  width: 104 * k, height: 104 * k,
                  decoration: BoxDecoration(color: Y.purple, borderRadius: BorderRadius.circular(28), boxShadow: const [BoxShadow(color: Y.purpleDark, offset: Offset(0, 6))]),
                  child: Icon(Icons.volume_up_rounded, color: Colors.white, size: 46 * k),
                ),
              ),
            ),
          ),
          Text('Tap to listen again', textAlign: TextAlign.center, style: Y.sub),
        ];
        break;
      case QuestionType.meaning:
        body = [_Card(Text(q.prompt ?? '', textAlign: TextAlign.center, style: TextStyle(fontFamily: Y.am, fontSize: 20 * k, fontWeight: FontWeight.w700, color: Y.ink)))];
        break;
      case QuestionType.gap:
        final parts = (q.prompt ?? '').split('____');
        body = [
          _Card(Column(children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: parts.first),
                const TextSpan(text: ' ______ ', style: TextStyle(color: Y.purple)),
                if (parts.length > 1) TextSpan(text: parts[1]),
              ]),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: Y.en, fontSize: 21 * k, fontWeight: FontWeight.w900, color: Y.ink, height: 1.35),
            ),
            if (q.promptAm != null) ...[const SizedBox(height: 4), Text(q.promptAm!, textAlign: TextAlign.center, style: Y.amSub)],
          ])),
        ];
        break;
      case QuestionType.reply:
        final sp = c.course.day(q.audioDay).speakers;
        final key = sp.entries.firstWhere((e) => e.value.name == q.speaker, orElse: () => sp.entries.first).key;
        body = [
          GestureDetector(
            onTap: () => q.promptAudio == null ? null : c.audio.play(q.promptAudio!),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Avatar(key, sp[key]!),
              const SizedBox(width: 8),
              Expanded(
                child: _Card(
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((q.speaker ?? '').toUpperCase(), style: Y.label.copyWith(color: const Color(0xFF13816A))),
                      SpokenText(q.prompt ?? '', word: c.audio.wordStream, style: Y.body.copyWith(fontSize: 16 * k)),
                      Text(q.promptAm ?? '', style: Y.amSub.copyWith(fontSize: 12.5)),
                    ]),
                    padding: const EdgeInsets.fromLTRB(13, 9, 13, 10)),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.volume_up_rounded, color: Y.purple),
            ]),
          ),
        ];
        break;
      case QuestionType.build:
        body = [
          _Card(Text(q.prompt ?? '', textAlign: TextAlign.center, style: TextStyle(fontFamily: Y.am, fontSize: 18 * k, fontWeight: FontWeight.w700, color: Y.ink))),
          // the sentence being built
          Container(
            constraints: BoxConstraints(minHeight: 70 * k),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: !c.answered ? Colors.white : c.answeredRight ? Y.ok : Y.wrong,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: !c.answered ? const Color(0xFFBFDCCF) : c.answeredRight ? Y.okBorder : Y.wrongBorder, width: 2),
            ),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < c.built.length; i++) _Tile(q.tiles[c.built[i]], inSentence: true, onTap: () => c.unpickTile(i)),
            ]),
          ),
          // the words to choose from (a used word leaves an empty space, so nothing jumps around)
          Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < q.tiles.length; i++)
              Visibility(
                visible: !c.built.contains(i),
                maintainSize: true, maintainAnimation: true, maintainState: true,
                child: _Tile(q.tiles[i], onTap: () => c.pickTile(i)),
              ),
          ]),
        ];
        break;
    }
    final page = _page(context,
        top: [
          LessonHeader(steps: _steps(c), current: _stepIndex(c, 'practice'), fraction: c.questionIndex / c.questions.length, onClose: onClose),
          _title(context, Icons.edit_rounded,
              q.retry ? 'Practice · one more try (${c.questionIndex - c.firstTryTotal + 1} of ${c.questions.length - c.firstTryTotal})' : 'Practice · question ${c.questionIndex + 1} of ${c.firstTryTotal}',
              _practiceColor, help),
        ],
        body: [
          _panel(context, _practicePanel, [
            if (from != null) Align(alignment: Alignment.centerLeft, child: from),
            ...body,
            for (var i = 0; i < q.options.length; i++) _Option(c, i, compact: four || k < .85),
          ]),
        ],
        foot: q.type == QuestionType.build && !c.answered
            ? YButton('Check', icon: Icons.check_rounded, trailing: true, onTap: c.canCheckBuild ? c.checkBuild : null)
            : (c.answered ? const SizedBox(height: 56) : null));
    // APP RULE: right or wrong, the same tray slides up over the bottom of the screen (see _Feedback)
    return Stack(clipBehavior: Clip.none, children: [
      page,
      if (c.answered) Positioned(left: 0, right: 0, bottom: 0, child: _Feedback.question(c)),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final String text;
  final bool inSentence;
  final VoidCallback onTap;
  const _Tile(this.text, {required this.onTap, this.inSentence = false});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: text,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 11, vertical: 7 * _k(context)),
            decoration: BoxDecoration(
              color: inSentence ? Y.soft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: inSentence ? const Color(0xFFE2CDE8) : Y.line, width: 2),
              boxShadow: const [BoxShadow(color: Y.line, offset: Offset(0, 3))],
            ),
            child: Text(text, style: TextStyle(fontFamily: Y.en, fontSize: 16 * _k(context), fontWeight: FontWeight.w800, color: Y.ink)),
          ),
        ),
      );
}

class _Option extends StatelessWidget {
  final LessonController c;
  final int k;
  final bool compact; // 4 long answers or a small phone: a little smaller so everything fits
  const _Option(this.c, this.k, {this.compact = false});
  @override
  Widget build(BuildContext context) {
    final q = c.question;
    final isRight = c.answered && k == q.answer, isWrong = c.answered && k == c.picked && k != q.answer;
    final bg = isRight ? Y.ok : isWrong ? Y.wrong : Colors.white;
    final border = isRight ? Y.okBorder : isWrong ? Y.wrongBorder : Y.line;
    final fg = isRight ? Y.okText : isWrong ? Y.wrongText : Y.ink;
    return Semantics(
      button: true,
      label: q.options[k],
      child: GestureDetector(
        onTap: c.answered ? null : () => c.answer(k),
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 44 : 56),
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 7 : 11),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: border, width: 2)),
          child: Row(children: [
            Expanded(child: Text(q.options[k], style: TextStyle(fontFamily: Y.en, fontSize: compact ? 14 : 16, fontWeight: FontWeight.w800, color: fg))),
            if (isRight) const Icon(Icons.check_circle_rounded, color: Y.okBorder),
            if (isWrong) const Icon(Icons.cancel_rounded, color: Color(0xFFE35D5D)),
          ]),
        ),
      ),
    );
  }
}

/// The one way the app says right or wrong, for every kind of question. Same tray, same parts, every time:
/// Yimi (happy or "oops") · icon + "Correct!" / "Not quite" (with Amharic) · the correct sentence in a white card
/// (tap to hear it again) · (wrong only) "This question will come back at the end." · Continue.
/// The controller plays a chime (up for right, down for wrong), a vibration, then the correct sentence.
class _Feedback extends StatelessWidget {
  final LessonController c;
  final bool ok, comesBack;
  final String en, am, audio;
  final VoidCallback onNext;
  const _Feedback({required this.c, required this.ok, required this.en, required this.am, required this.audio, required this.onNext, this.comesBack = false});

  /// The tray for a practice question.
  factory _Feedback.question(LessonController c) => _Feedback(
      c: c, ok: c.answeredRight, en: c.question.en, am: c.question.am, audio: c.question.audio,
      comesBack: !c.answeredRight && !c.question.retry, onNext: c.nextQuestion);

  @override
  Widget build(BuildContext context) {
    final t = c.course.text;
    final head = t.get(ok ? 'right' : 'wrong'), label = t.get('answer_label'), back = t.get('comes_back');
    // strong solid colours so the tray never looks like the light-green right answer above it
    const fg = Colors.white;
    final accent = ok ? const Color(0xFF178A52) : const Color(0xFFC94242);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 40, end: 0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      builder: (_, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: ok ? const [Color(0xFF23A866), Color(0xFF178A52)] : const [Color(0xFFE25A5A), Color(0xFFC94242)],
                begin: Alignment.topCenter, end: Alignment.bottomCenter),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: const [BoxShadow(color: Color(0x24280A32), blurRadius: 24, offset: Offset(0, -8))],
          ),
          child: SafeArea(
            top: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.only(right: 76),
                child: Row(children: [
                  CircleAvatar(radius: 20, backgroundColor: Colors.white, child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, color: accent, size: 22)),
                  const SizedBox(width: 10),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(head.en, style: TextStyle(fontFamily: Y.en, fontSize: 22, fontWeight: FontWeight.w900, color: fg)),
                    Text(head.am, style: Y.amSub.copyWith(color: fg)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => c.audio.play(audio),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${label.en.toUpperCase()} · ${label.am}', style: Y.label.copyWith(color: Y.mute)),
                        const SizedBox(height: 2),
                        Text(en, style: const TextStyle(fontFamily: Y.en, fontSize: 15, fontWeight: FontWeight.w800, color: Y.ink, height: 1.35)),
                        Text(am, style: Y.amSub),
                      ]),
                    ),
                    const Icon(Icons.volume_up_rounded, color: Y.purple),
                  ]),
                ),
              ),
              if (comesBack) ...[
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.replay_rounded, size: 16, color: fg),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(back.en, style: TextStyle(fontFamily: Y.en, fontSize: 13, fontWeight: FontWeight.w800, color: fg)),
                      Text(back.am, style: Y.amSub.copyWith(color: fg, fontSize: 12)),
                    ]),
                  ),
                ]),
              ],
              const SizedBox(height: 12),
              YButton.white('Continue', textColor: accent, shadow: ok ? const Color(0xFF0F6B3E) : const Color(0xFF9A2E2E),
                  icon: Icons.chevron_right_rounded, trailing: true, onTap: onNext),
            ]),
          ),
        ),
        Positioned(right: 10, top: -46, child: Yimi(ok ? 'yay' : 'oops', width: 76)),
      ]),
    );
  }
}

// ------------------------------------------------------------------ activities (step 2 on some days)

/// Upcoming Talk lines are shown blurred, so the learner sees that more is coming but can't read ahead.
Widget _blurIf(bool on, Widget child) => on ? ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 2.2, sigmaY: 2.2), child: child) : child;

/// Match the pairs: English cards on the left, their Amharic meanings (shuffled) on the right.
class _Match extends StatelessWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Match(this.c, {required this.onClose});

  @override
  Widget build(BuildContext context) {
    final t = c.course.text, rounds = c.day.activity!.rounds.length, k = _k(context);
    final pairs = c.pairs;
    // APP RULE: a found pair shares one colour on both cards: purple, yellow, green, blue
    const pairBg = [Color(0xFFF3DDF6), Color(0xFFFFF0B8), Color(0xFFD6F3E6), Color(0xFFDCEAFD)];
    const pairLine = [Color(0xFFB04CA4), Color(0xFFE9B400), Color(0xFF2BA57A), Color(0xFF3D7BD9)];
    Widget card(String text, {required bool am, required int key, required VoidCallback onTap}) {
      final done = c.matched.contains(key);
      final pc = c.pairColor[key] ?? 0;
      final sel = !am && c.selected == key;
      final wrong = am ? c.lastWrongAm == key : c.selected == key && c.missed.contains(key);
      return Expanded(
        child: _Shake(
          trigger: wrong ? c.wrongTaps : 0,
          child: Semantics(
            button: true,
            label: text,
            child: GestureDetector(
              onTap: done ? null : onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                alignment: Alignment.center,
                transform: sel ? Matrix4.translationValues(0, -2, 0) : null,
                decoration: BoxDecoration(
                  color: done ? pairBg[pc] : sel ? const Color(0xFFF6E8F8) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: done ? pairLine[pc] : sel ? Y.purple : const Color(0xFFE6DDEF), width: 2.5),
                  boxShadow: done ? null : [BoxShadow(color: sel ? Y.purple : const Color(0xFFE6DDEF), offset: const Offset(0, 4))],
                ),
                child: Opacity(
                  opacity: 1,
                  child: Text(text, textAlign: TextAlign.center,
                      style: am
                          ? TextStyle(fontFamily: Y.am, fontSize: 13 * k, fontWeight: FontWeight.w700, color: Y.ink, height: 1.3)
                          : TextStyle(fontFamily: Y.en, fontSize: 13.5 * k, fontWeight: FontWeight.w800, color: Y.ink, height: 1.3)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return _page(context,
        top: [
          LessonHeader(steps: _steps(c), current: _stepIndex(c, 'match'), fraction: c.round / rounds, onClose: onClose),
          _title(context, Icons.extension_rounded, rounds > 1 ? '${t.activity('match', 'title').en} · round ${c.round + 1} of $rounds' : t.activity('match', 'title').en,
              _practiceColor, t.activity('match', 'help')),
        ],
        body: [
          // column labels
          Row(children: [
            Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.volume_up_rounded, size: 14, color: Y.mute),
              const SizedBox(width: 4),
              Text('ENGLISH', style: Y.label.copyWith(color: Y.mute)),
            ])),
            const SizedBox(width: 8),
            Expanded(child: Center(child: Text('አማርኛ', style: Y.label.copyWith(color: Y.mute)))),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: (pairs.length * 82.0) * k,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: Column(children: [for (var i = 0; i < pairs.length; i++) card(pairs[i].en, am: false, key: i, onTap: () => c.tapEnglish(i))])),
              const SizedBox(width: 8),
              Expanded(child: Column(children: [for (final i in c.amOrder) card(pairs[i].am, am: true, key: i, onTap: () => c.tapAmharic(i))])),
            ]),
          ),
          // one bar per round: done = purple, now = yellow
          if (rounds > 1) ...[
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var j = 0; j < rounds; j++)
                Container(
                  width: 26, height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                      color: j < c.round ? Y.purple : j == c.round ? Y.yellow : const Color(0xFFE6DDEF), borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ],
        ]);
  }
}

/// Shakes its child sideways each time [trigger] changes to a new non-zero value.
class _Shake extends StatelessWidget {
  final int trigger;
  final Widget child;
  const _Shake({required this.trigger, required this.child});
  @override
  Widget build(BuildContext context) => trigger == 0
      ? child
      : TweenAnimationBuilder<double>(
          key: ValueKey(trigger),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          builder: (_, v, ch) => Transform.translate(offset: Offset(math.sin(v * math.pi * 4) * 6 * (1 - v), 0), child: ch),
          child: child);
}

/// Fix the mistake: tap the one wrong word. Then the usual feedback tray (the correct sentence plays).
class _Fix extends StatelessWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Fix(this.c, {required this.onClose});

  @override
  Widget build(BuildContext context) {
    final t = c.course.text, it = c.fixItem, n = c.day.activity!.items.length, k = _k(context);
    final answered = c.fixRight != null;
    final from = it.fromDay == null ? null : YChip(c.day.day - it.fromDay! == 1 ? 'From yesterday' : 'From ${c.day.day - it.fromDay!} days ago', old: true);
    Widget word(int i) {
      final isWrongWord = i == it.wrong, tapped = c.fixTapped == i;
      final showFix = answered && isWrongWord;
      final missed = answered && tapped && !isWrongWord;
      return Semantics(
        button: true,
        label: it.tokens[i],
        child: GestureDetector(
          onTap: answered ? null : () => c.tapWord(i),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8 * k),
            decoration: BoxDecoration(
              color: showFix ? Y.ok : missed ? const Color(0xFFFDEDED) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: showFix ? Y.okBorder : missed ? const Color(0xFFEF8B8B) : Y.line, width: 2),
              boxShadow: const [BoxShadow(color: Y.line, offset: Offset(0, 3))],
            ),
            child: showFix
                ? Text.rich(TextSpan(children: [
                    TextSpan(text: it.tokens[i], style: const TextStyle(decoration: TextDecoration.lineThrough, color: Color(0xFFC94242), fontWeight: FontWeight.w700)),
                    const TextSpan(text: ' '),
                    TextSpan(text: it.right, style: const TextStyle(color: Color(0xFF13704F), fontWeight: FontWeight.w900)),
                  ]), style: TextStyle(fontFamily: Y.en, fontSize: 17 * k))
                : Text(it.tokens[i], style: TextStyle(fontFamily: Y.en, fontSize: 17 * k, fontWeight: FontWeight.w900, color: missed ? const Color(0xFF9B2C2C) : Y.ink)),
          ),
        ),
      );
    }

    final page = _page(context,
        top: [
          LessonHeader(steps: _steps(c), current: _stepIndex(c, 'fix'), fraction: c.fixIndex / n, onClose: onClose),
          _title(context, Icons.search_rounded, '${t.activity('fix', 'title').en} · ${c.fixIndex + 1} of $n', _practiceColor, t.activity('fix', 'help')),
        ],
        body: [
          _panel(context, _practicePanel, [
            if (from != null) Align(alignment: Alignment.centerLeft, child: from),
            _Card(Column(children: [
              Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 8, children: [for (var i = 0; i < it.tokens.length; i++) word(i)]),
              const SizedBox(height: 12),
              Text(it.am, textAlign: TextAlign.center, style: Y.amSub),
            ])),
          ]),
        ],
        foot: answered ? const SizedBox(height: 56) : null);
    return Stack(clipBehavior: Clip.none, children: [
      page,
      if (answered)
        Positioned(left: 0, right: 0, bottom: 0, child: _Feedback(c: c, ok: c.fixRight!, en: it.en, am: it.am, audio: it.audio, onNext: c.nextFix)),
    ]);
  }
}

/// Finish the chat: a text chat from an earlier conversation; choose each of your replies.
class _Chat extends StatefulWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Chat(this.c, {required this.onClose});
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final _scroll = ScrollController();
  int _seen = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, a = c.day.activity!, t = c.course.text, ago = c.day.day - a.fromDay;
    final who = a.speakers.entries.where((e) => e.key != 'learner').toList();
    if (c.shown != _seen) {
      _seen = c.shown;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      });
    }
    final reply = c.replyNeeded;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LessonHeader(steps: _steps(c), current: _stepIndex(c, 'chat'), fraction: c.shown / c.messages.length, onClose: widget.onClose),
        const SizedBox(height: 10),
        Row(children: [
          if (who.isNotEmpty) Avatar(who.first.key, who.first.value, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.activity('chat', 'title').en, style: Y.h2.copyWith(fontSize: 18)),
              Text('${t.activity('chat', 'help').en} · ${t.activity('chat', 'help').am}', style: Y.amSub.copyWith(fontSize: 12)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFFEEF4FB), borderRadius: BorderRadius.circular(22)),
            clipBehavior: Clip.antiAlias,
            child: ListView(controller: _scroll, padding: const EdgeInsets.all(12), children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                  child: Text(ago == 1 ? 'From yesterday' : 'From $ago days ago', style: Y.label.copyWith(color: Y.mute)),
                ),
              ),
              for (var i = 0; i < c.shown; i++) _msg(c.messages[i], a.speakers),
              if (c.typing)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                    child: const Text('• • •', style: TextStyle(color: Color(0xFFB9A6C4), fontWeight: FontWeight.w900)),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        if (reply != null) ...[
          Row(children: [
            const Icon(Icons.mic_rounded, size: 15, color: Y.purple),
            const SizedBox(width: 6),
            Text('Your reply', style: Y.label.copyWith(color: Y.purple)),
          ]),
          const SizedBox(height: 6),
          for (var j = 0; j < reply.options.length; j++) _choice(c, reply, j),
        ] else if (c.chatDone)
          YButton('Continue', icon: Icons.chevron_right_rounded, trailing: true, onTap: c.finishChat)
        else
          const SizedBox(height: 56),
      ]),
    );
  }

  Widget _msg(ChatMessage m, Map<String, Speaker> sp) {
    final me = m.speaker == 'learner';
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 290),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
        decoration: BoxDecoration(
          color: me ? const Color(0xFFFFE47A) : Colors.white,
          borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18), topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(me ? 18 : 6), bottomRight: Radius.circular(me ? 6 : 18)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!me) Text((sp[m.speaker]?.name ?? '').toUpperCase(), style: const TextStyle(fontFamily: Y.en, fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF13816A))),
          Text(m.en, style: const TextStyle(fontFamily: Y.en, fontSize: 15, fontWeight: FontWeight.w800, color: Y.ink, height: 1.35)),
          Text(m.am, style: Y.amSub.copyWith(fontSize: 12, color: me ? const Color(0xFF5C4500) : Y.mute)),
        ]),
      ),
    );
  }

  Widget _choice(LessonController c, ChatMessage m, int j) {
    final picked = c.chatPicked;
    final right = picked != null && j == m.answer, wrong = picked == j && j != m.answer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        label: m.options[j],
        child: GestureDetector(
          onTap: picked == null ? () => c.chooseReply(j) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: right ? Y.ok : wrong ? const Color(0xFFFDEDED) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: right ? Y.okBorder : wrong ? const Color(0xFFEF8B8B) : Y.line, width: 2),
            ),
            child: Text(m.options[j], style: const TextStyle(fontFamily: Y.en, fontSize: 13.5, fontWeight: FontWeight.w800, color: Y.ink)),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ talk
class _Talk extends StatefulWidget {
  final LessonController c;
  final VoidCallback onClose;
  const _Talk(this.c, {required this.onClose});
  @override
  State<_Talk> createState() => _TalkState();
}

class _TalkState extends State<_Talk> {
  final _keys = <int, GlobalKey>{};
  int _shown = -2;

  void _scrollToCurrent() {
    final k = widget.c.line;
    if (k == _shown) return;
    _shown = k;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[k]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .4, duration: const Duration(milliseconds: 300));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, t = c.course.text, cv = c.conversation, sp = c.talkDay.speakers;
    final people = sp.entries.where((e) => e.key != 'learner').toList();
    final others = _listEn(people.map((e) => e.value.name).toList());
    final othersAm = _withAm(sp.entries.where((e) => e.key != 'learner').map((e) => e.value.nameAm).toList());
    _scrollToCurrent();
    String main;
    IconData mainIcon = Icons.chevron_right_rounded;
    bool enabled = true;
    if (c.line < 0) {
      main = 'Play the conversation';
      mainIcon = Icons.play_arrow_rounded;
    } else if (c.isLastLine) {
      main = 'Finish the lesson';
    } else if (c.paused) {
      main = 'Continue';
      mainIcon = Icons.play_arrow_rounded;
    } else if (c.waitingForLearner) {
      main = 'I said it · Next line';
    } else {
      main = 'Listening…';
      enabled = false;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LessonHeader(
            steps: _steps(c), current: _stepIndex(c, 'talk'), fraction: (c.line + 1) / cv.length, onClose: widget.onClose),
        const SizedBox(height: 10),
        // a calm header: the people's faces + one title. Only the conversation scrolls.
        Row(children: [
          SizedBox(
            width: 38.0 + 26 * (people.take(3).length - 1),
            height: 38,
            child: Stack(children: [
              for (var i = 0; i < people.take(3).length; i++)
                Positioned(left: 26.0 * i, child: Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Y.bg, spreadRadius: 3)]),
                  child: Avatar(people[i].key, people[i].value, size: 38))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.get('talk_title').en.replaceAll('{name}', others), style: Y.h2.copyWith(fontSize: 18, height: 1.2)),
              Text(t.get('talk_title').am.replaceAll('{name}', othersAm), style: Y.amSub.copyWith(fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        // the conversation sits on its own light-blue panel
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFEEF4FB),
              borderRadius: BorderRadius.circular(22),
            ),
            clipBehavior: Clip.antiAlias,
            // only lines already reached + the next one are shown, so the screen stays calm
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 2), children: [
              for (var k = 0; k < cv.length; k++) _bubble(c, k, cv[k], sp),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        if (c.line < 0) ...[HelpBox(t.get('talk_help')), const SizedBox(height: 8)],
        if (c.waitingForLearner && !c.isLastLine) ...[_YourTurn(t.get('your_turn')), const SizedBox(height: 10)],
        // three different buttons, each with its own colour
        Row(children: [
          Expanded(child: _ctl(Icons.slow_motion_video_rounded, 'Slower', c.slow, c.toggleSlow, const Color(0xFFDFF3EC), const Color(0xFF13704F), const Color(0xFF1F9D74))),
          const SizedBox(width: 8),
          Expanded(child: _ctl(Icons.replay_rounded, 'Replay', false, c.line < 0 ? null : c.replayLine, const Color(0xFFFFE9D9), const Color(0xFFB4501A), const Color(0xFFF07B2E))),
          const SizedBox(width: 8),
          Expanded(child: _ctl(c.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, c.paused ? 'Play' : 'Pause', c.paused, c.line < 0 ? null : c.togglePause,
              const Color(0xFFF1E3F6), Y.purple, Y.purple)),
        ]),
        const SizedBox(height: 10),
        c.line >= 0 && c.isLastLine
            ? YButton.yellow(main, icon: mainIcon, trailing: true, onTap: c.talkMainButton)
            : YButton(main, icon: mainIcon, trailing: mainIcon == Icons.chevron_right_rounded, onTap: enabled ? c.talkMainButton : null),
      ]),
    );
  }

  Widget _ctl(IconData icon, String label, bool on, VoidCallback? onTap, Color tint, Color ink, Color solid) => Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? .4 : 1,
            child: Container(
              height: 38,
              decoration: BoxDecoration(color: on ? solid : tint, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 16, color: on ? Colors.white : ink),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(fontFamily: Y.en, fontSize: 12.5, fontWeight: FontWeight.w900, color: on ? Colors.white : ink)),
              ]),
            ),
          ),
        ),
      );

  Widget _bubble(LessonController c, int k, Line ln, Map<String, Speaker> sp) {
    final me = ln.isLearner, now = k == c.line, later = k > c.line;
    final name = me ? 'You' : (sp[ln.speaker]?.name ?? ln.speaker);
    final label = name.toUpperCase();
    // your line now = yellow; their line now = white with a thin green ring; others plain
    final bg = now && me ? const Color(0xFFFFE47A) : (me ? const Color(0xFFF4E6F8) : Colors.white);
    final border = now && !me ? const Color(0xFF9ADBC3) : Colors.transparent;
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20), topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(me ? 20 : 6), bottomRight: Radius.circular(me ? 6 : 20)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontFamily: Y.en, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .5, color: now && me ? Y.ink : me ? Y.purple : const Color(0xFF13816A))),
        const SizedBox(height: 2),
        SpokenText(ln.en,
            word: now ? c.audio.wordStream : null,
            highlight: now && me ? Colors.white : Y.yellow,
            style: const TextStyle(fontFamily: Y.en, fontSize: 15.5, fontWeight: FontWeight.w800, color: Y.ink, height: 1.35)),
        const SizedBox(height: 3),
        Text(ln.am, style: Y.amSub.copyWith(fontSize: 12)),
      ]),
    );
    final key = _keys.putIfAbsent(k, () => GlobalKey());
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: '$name: ${ln.en}. Tap to hear it again.',
        child: GestureDetector(
          onTap: () => c.tapLine(k),
          child: Opacity(
            opacity: later ? .6 : 1,
            child: _blurIf(later, Row(mainAxisAlignment: me ? MainAxisAlignment.end : MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Flexible(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: bubble)),
            ])),
          ),
        ),
      ),
    );
  }
}

/// "Your turn": bold yellow bar with a pulsing mic, so the learner can't miss it.
class _YourTurn extends StatefulWidget {
  final Bilingual text;
  const _YourTurn(this.text);
  @override
  State<_YourTurn> createState() => _YourTurnState();
}

class _YourTurnState extends State<_YourTurn> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        decoration: BoxDecoration(
          color: Y.yellow,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Y.yellowDark, offset: Offset(0, 3))],
        ),
        child: Row(children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, child) => Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Y.purple.withOpacity(.35 * (1 - _pulse.value)), spreadRadius: 7 * _pulse.value)],
              ),
              child: child,
            ),
            child: const Icon(Icons.mic_rounded, color: Y.purple, size: 17),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.text.en, style: const TextStyle(fontFamily: Y.en, fontSize: 14, fontWeight: FontWeight.w900, color: Y.ink)),
              Text(widget.text.am, style: const TextStyle(fontFamily: Y.am, fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF5C4500))),
            ]),
          ),
        ]),
      );
}

// ------------------------------------------------------------------ done
class _Done extends StatelessWidget {
  final LessonController c;
  const _Done(this.c);
  @override
  Widget build(BuildContext context) {
    final d = c.day, words = d.words ?? c.talkDay.words, chal = d.challenge ?? c.talkDay.challenge, k = _k(context);
    final left = 30 - d.step;
    return _page(context,
        body: [
          Container(
            padding: EdgeInsets.fromLTRB(18, 16 * k, 128 * k, 16 * k),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFA8339B), Color(0xFF6A1B7A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [BoxShadow(color: Color(0xFF57134F), offset: Offset(0, 6))],
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d.kind == DayKind.summit ? 'You reached the top!' : 'Lesson done!'} · Day ${d.day}',
                    style: const TextStyle(fontFamily: Y.en, fontWeight: FontWeight.w900, color: Y.yellow)),
                const SizedBox(height: 4),
                Text(d.isReview ? 'Review day done' : d.title, style: Y.h2.copyWith(color: Colors.white, fontSize: 24 * k)),
                Text(d.titleAm, style: Y.amSub.copyWith(color: const Color(0xFFF1CDEB))),
              ]),
              Positioned(right: -124 * k, top: -6, child: Yimi(d.kind == DayKind.summit ? 'streak' : 'yay', width: 112 * k, halo: true)),
            ]),
          ),
          Row(children: [
            _stat('${d.isReview ? c.firstTryTotal : d.phrases.length}', d.isReview ? 'phrases reviewed' : 'new phrases'),
            const SizedBox(width: 8),
            _stat('${c.scoreRight}/${c.scoreTotal}', 'right first time'),
            const SizedBox(width: 8),
            _stat(left > 0 ? '$left' : '⚑', left > 0 ? 'steps to the top' : 'at the top!'),
          ]),
          // Today's words: a quote card (cream, yellow edge, big quote mark)
          if (words != null)
            Container(
              padding: EdgeInsets.fromLTRB(14, 12 * k, 44, 12 * k),
              decoration: const BoxDecoration(
                color: Color(0xFFFFFBEF),
                borderRadius: BorderRadius.only(topLeft: Radius.circular(8), bottomLeft: Radius.circular(8), topRight: Radius.circular(20), bottomRight: Radius.circular(20)),
                border: Border(left: BorderSide(color: Y.yellow, width: 6)),
                boxShadow: [BoxShadow(color: Color(0xFFF1E2B5), offset: Offset(0, 3))],
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned(right: -34, top: -16, child: Text('“', style: TextStyle(fontFamily: 'serif', fontSize: 64, fontWeight: FontWeight.w900, color: Y.yellow, height: 1))),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text("TODAY'S WORDS", style: Y.label.copyWith(color: const Color(0xFF9A6B00))),
                  const SizedBox(height: 3),
                  Text(words.en, style: const TextStyle(fontFamily: Y.en, fontSize: 15, fontWeight: FontWeight.w900, color: Y.ink, height: 1.35)),
                  const SizedBox(height: 2),
                  Text(words.am, style: Y.amSub.copyWith(fontSize: 13)),
                ]),
              ]),
            ),
          // Try it today: a green action card
          if (chal != null)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12 * k),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF22A77C), Color(0xFF13816A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Color(0xFF0E6552), offset: Offset(0, 4))],
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(.22), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.star_rounded, color: Colors.white)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('TRY IT TODAY', style: Y.label.copyWith(color: const Color(0xFFC9F5E6))),
                    Text(chal.en, style: Y.body.copyWith(fontSize: 14, color: Colors.white)),
                    Text(chal.am, style: Y.amSub.copyWith(fontSize: 12.5, color: const Color(0xFFDDF7EE))),
                  ]),
                ),
              ]),
            ),
        ],
        foot: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          YButton('See your mountain', icon: Icons.landscape_rounded, onTap: c.showMountain),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DailyLessonPage(course: c.course, day: c.day, replay: true, replayKind: 'same_day'))),
            icon: const Icon(Icons.replay_rounded, color: Y.purple, size: 18),
            label: Text(c.course.text.get('repeat').en, style: const TextStyle(fontFamily: Y.en, fontWeight: FontWeight.w900, color: Y.purple, fontSize: 15)),
          ),
        ]));
  }

  Widget _stat(String big, String small) => Expanded(
        child: _Card(
            Column(children: [
              Text(big, style: const TextStyle(fontFamily: Y.en, fontSize: 22, fontWeight: FontWeight.w900, color: Y.purple)),
              Text(small, textAlign: TextAlign.center, style: const TextStyle(fontFamily: Y.en, fontSize: 11.5, fontWeight: FontWeight.w800, color: Y.mute)),
            ]),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4)),
      );
}
