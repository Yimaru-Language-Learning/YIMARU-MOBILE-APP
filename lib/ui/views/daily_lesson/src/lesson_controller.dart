import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/daily_lesson_service.dart';
import 'audio.dart';
import 'models.dart';
import 'progress.dart';

/// cheerPractice = the cheer after step 2, whichever activity it was.
enum LessonStep { intro, learn, cheerLearn, practice, match, fix, chat, cheerPractice, talk, done, mountain }

/// The whole daily lesson as one state machine. Screens only read from it and call its methods.
class LessonController extends ChangeNotifier {
  final Course course;
  final Day day;
  final LessonAudio audio;
  final bool isReplay;
  final String? replayKind;
  final String sessionId;
  final Random _rnd;

  LessonController({
    required this.course,
    required this.day,
    required this.audio,
    this.isReplay = false,
    this.replayKind,
    String? sessionId,
    Random? random,
  })  : sessionId = sessionId ?? const Uuid().v4(),
        _rnd = random ?? Random() {
    // pick one of the 3 practice sets at random, so the day feels different when repeated
    questions = List.of(day.practiceSets[_rnd.nextInt(day.practiceSets.length)]);
    firstTryTotal = questions.length;
    // review days replay the conversation of one of the week's days, picked at random
    talkDay = day.isReview ? course.day(day.talkFromDays[_rnd.nextInt(day.talkFromDays.length)]) : day;
    _trackStage('intro');
  }

  void _trackStage(
    String stage, {
    int? talkLinesConfirmed,
    int? talkLinesTotal,
  }) {
    if (!locator.isRegistered<DailyLessonService>()) return;
    locator<DailyLessonService>().trackEvent(
      sessionId: sessionId,
      dayNumber: day.day,
      stage: stage,
      isReplay: isReplay,
      replayKind: replayKind,
      talkLinesConfirmed: talkLinesConfirmed,
      talkLinesTotal: talkLinesTotal,
    );
  }

  void _trackAttempt({
    required int questionIndex,
    required String questionType,
    required bool isCorrect,
    String? itemText,
  }) {
    if (!locator.isRegistered<DailyLessonService>()) return;
    locator<DailyLessonService>().trackAttempt(
      sessionId: sessionId,
      dayNumber: day.day,
      questionIndex: questionIndex,
      questionType: questionType,
      isCorrect: isCorrect,
      itemText: itemText,
    );
  }

  LessonStep step = LessonStep.intro;
  late final Day talkDay;

  // ---------- Learn ----------
  int phraseIndex = 0;
  Phrase get phrase => day.phrases[phraseIndex];
  Future<void> playPhrase({bool slow = false}) => audio.play(day.phraseAudio(phraseIndex), speed: slow ? 0.75 : 1.0);

  void start() {
    step = day.isReview ? LessonStep.practice : LessonStep.learn;
    _trackStage(step == LessonStep.learn ? 'learn' : 'practice');
    notifyListeners();
    if (step == LessonStep.learn) playPhrase();
  }

  void nextPhrase() {
    if (phraseIndex < day.phrases.length - 1) {
      phraseIndex++;
      notifyListeners();
      playPhrase();
    } else {
      audio.stop();
      step = LessonStep.cheerLearn;
      notifyListeners();
    }
  }

  // ---------- Practice (step 2 on days without an activity) ----------
  // Choice questions are checked the moment an answer is tapped; build is checked with "Check".
  // Wrong answers come back once at the end and do not count again. Score = right on the first try.
  late List<Question> questions;
  late final int firstTryTotal;
  int questionIndex = 0;
  int rightFirstTry = 0;
  int? picked; // choice questions: the option tapped
  bool? correct; // null until the question is answered
  final List<int> built = []; // build: indexes into question.tiles, in the order tapped

  Question get question => questions[questionIndex];
  bool get answered => correct != null;
  bool get answeredRight => correct == true;
  bool get canCheckBuild => built.length >= question.answerTiles.length;

  void startPractice() {
    step = LessonStep.practice;
    questionIndex = 0;
    _reset();
    _trackStage('practice');
    notifyListeners();
    _autoplayQuestion();
  }

  void _reset() {
    picked = null;
    correct = null;
    built.clear();
  }

  void _autoplayQuestion() {
    final q = question;
    if (q.type == QuestionType.listen) audio.play(q.audio);
    if (q.type == QuestionType.reply && q.promptAudio != null) audio.play(q.promptAudio!);
  }

  void answer(int option) {
    if (answered) return;
    picked = option;
    _result(option == question.answer);
  }

  // build: tap a word to add it, tap it in the sentence to take it back
  void pickTile(int k) {
    if (answered || built.contains(k)) return;
    built.add(k);
    notifyListeners();
  }

  void unpickTile(int position) {
    if (answered) return;
    built.removeAt(position);
    notifyListeners();
  }

  void checkBuild() {
    if (answered || !canCheckBuild) return;
    final said = built.map((k) => question.tiles[k]).join(' ');
    _result(said == question.answerTiles.join(' '));
  }

  void _result(bool right) {
    correct = right;
    if (!question.retry) {
      _trackAttempt(
        questionIndex: questionIndex,
        questionType: question.type.name,
        isCorrect: right,
        itemText: question.en,
      );
      if (right) {
        rightFirstTry++;
      } else {
        questions.add(question.asRetry());
      }
    }
    notifyListeners();
    // APP RULE: the same signal for every answer: chime + vibration, then the correct sentence plays
    final q = question;
    audio.feedback(right).then((_) {
      if (answered && question == q) audio.play(q.audio);
    });
  }

  void nextQuestion() {
    audio.stop();
    if (questionIndex < questions.length - 1) {
      questionIndex++;
      _reset();
      notifyListeners();
      _autoplayQuestion();
    } else {
      _endStep2();
    }
  }

  /// Step 2 of the day: Practice, or the day's activity (match / fix / chat).
  void startStep2() {
    switch (day.activityType) {
      case 'match':
        return _startMatch();
      case 'fix':
        return _startFix();
      case 'chat':
        return _startChat();
      default:
        return startPractice();
    }
  }

  /// The score shown after step 2 and on the done screen: right the first time, out of how many.
  int get scoreRight => day.activity == null ? rightFirstTry : actRight;
  int get scoreTotal => day.activity == null ? firstTryTotal : day.activity!.total;
  int actRight = 0;

  void _endStep2() {
    audio.stop();
    step = LessonStep.cheerPractice;
    notifyListeners();
  }

  // ---------- Match the pairs ----------
  // Rounds of 4. Tap an English card (it plays), then its meaning. Right: both lock in green.
  // Wrong: both shake, try again. Score = pairs found without a wrong tap.
  int round = 0;
  int? selected; // English card tapped
  final Set<int> matched = {};
  final Set<int> missed = {};
  /// pair -> colour number (0 = 1st pair found: purple, 1 = yellow, 2 = green, 3 = blue). Both cards of a pair share it.
  final Map<int, int> pairColor = {};
  List<int> amOrder = const []; // the Amharic cards in a shuffled order
  int wrongTaps = 0; // goes up on every wrong tap, so the screen can shake the two cards
  int? lastWrongAm;

  List<MatchPair> get pairs => day.activity!.rounds[round];

  void _startMatch() {
    step = LessonStep.match;
    round = 0;
    actRight = 0;
    _newRound();
    _trackStage('match');
    notifyListeners();
  }

  void _newRound() {
    selected = null;
    matched.clear();
    missed.clear();
    pairColor.clear();
    amOrder = List.generate(pairs.length, (i) => i)..shuffle(_rnd);
  }

  void tapEnglish(int k) {
    if (matched.contains(k)) return;
    selected = k;
    notifyListeners();
    audio.play(pairs[k].audio);
  }

  int get _matchRoundOffset {
    var offset = 0;
    for (var i = 0; i < round; i++) {
      offset += day.activity!.rounds[i].length;
    }
    return offset;
  }

  void tapAmharic(int k) {
    final sel = selected;
    if (sel == null || matched.contains(k)) return;
    if (k == sel) {
      pairColor[k] = matched.length;
      matched.add(k);
      if (!missed.contains(k)) {
        actRight++;
        _trackAttempt(
          questionIndex: _matchRoundOffset + k,
          questionType: 'match',
          isCorrect: true,
          itemText: pairs[k].en,
        );
      }
      selected = null;
      audio.feedback(true);
      notifyListeners();
      if (matched.length == pairs.length) {
        Future.delayed(const Duration(milliseconds: 700), () {
          if (step != LessonStep.match) return;
          if (round < day.activity!.rounds.length - 1) {
            round++;
            _newRound();
            notifyListeners();
          } else {
            _endStep2();
          }
        });
      }
    } else {
      if (missed.add(sel)) {
        _trackAttempt(
          questionIndex: _matchRoundOffset + sel,
          questionType: 'match',
          isCorrect: false,
          itemText: pairs[sel].en,
        );
      }
      lastWrongAm = k;
      wrongTaps++;
      audio.feedback(false);
      notifyListeners();
    }
  }

  // ---------- Fix the mistake ----------
  // Tap the one wrong word. Then the usual feedback tray with the correct sentence (it plays).
  int fixIndex = 0;
  int? fixTapped;
  bool? fixRight;
  FixItem get fixItem => day.activity!.items[fixIndex];

  void _startFix() {
    step = LessonStep.fix;
    fixIndex = 0;
    actRight = 0;
    fixTapped = null;
    fixRight = null;
    _trackStage('fix');
    notifyListeners();
  }

  void tapWord(int k) {
    if (fixRight != null) return;
    fixTapped = k;
    fixRight = k == fixItem.wrong;
    if (fixRight!) actRight++;
    _trackAttempt(
      questionIndex: fixIndex,
      questionType: 'fix',
      isCorrect: fixRight!,
      itemText: fixItem.en,
    );
    notifyListeners();
    final it = fixItem;
    audio.feedback(fixRight!).then((_) {
      if (step == LessonStep.fix && fixItem == it) audio.play(it.audio);
    });
  }

  void nextFix() {
    if (fixIndex < day.activity!.items.length - 1) {
      fixIndex++;
      fixTapped = null;
      fixRight = null;
      notifyListeners();
    } else {
      _endStep2();
    }
  }

  // ---------- Finish the chat ----------
  // The other person's messages arrive one by one and play. On your turn choose a reply from 3.
  // Right: it is sent and plays. Wrong: it turns red, the right one is shown, then it is sent.
  int shown = 0; // messages on screen
  bool typing = false; // "…" bubble before the next message
  int? chatPicked;
  List<ChatMessage> get messages => day.activity!.messages;
  ChatMessage? get replyNeeded => !typing && shown < messages.length && messages[shown].isMine ? messages[shown] : null;
  bool get chatDone => shown >= messages.length;

  void _startChat() {
    step = LessonStep.chat;
    shown = 0;
    actRight = 0;
    chatPicked = null;
    _trackStage('chat');
    notifyListeners();
    _chatNext();
  }

  Future<void> _chatNext() async {
    if (step != LessonStep.chat || chatDone || messages[shown].isMine) {
      notifyListeners(); // finished, or waiting for the learner to choose
      return;
    }
    final m = messages[shown];
    typing = true;
    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 700));
    if (step != LessonStep.chat) return;
    typing = false;
    shown++;
    notifyListeners();
    await audio.play(m.audio);
    _chatNext();
  }

  Future<void> chooseReply(int j) async {
    final m = replyNeeded;
    if (m == null || chatPicked != null) return;
    chatPicked = j;
    final ok = j == m.answer;
    if (ok) actRight++;
    _trackAttempt(
      questionIndex: shown,
      questionType: 'chat',
      isCorrect: ok,
      itemText: m.en,
    );
    notifyListeners();
    await audio.feedback(ok);
    await Future.delayed(Duration(milliseconds: ok ? 200 : 900));
    if (step != LessonStep.chat) return;
    chatPicked = null;
    shown++;
    notifyListeners();
    await audio.play(m.audio);
    _chatNext();
  }

  void finishChat() => _endStep2();

  // ---------- Talk ----------
  // Other people's lines play and move on by themselves. On the learner's line the voice plays once,
  // then the app waits for "I said it". Tapping any line plays from there. No skipping.
  int line = -1; // -1 = not started
  bool paused = false;
  bool slow = false;
  final Set<int> _confirmedLearnerLines = {};
  List<Line> get conversation => talkDay.conversation;
  int get _talkLinesTotal => conversation.where((l) => l.isLearner).length;
  Line? get currentLine => line >= 0 && line < conversation.length ? conversation[line] : null;
  bool get isLastLine => line >= conversation.length - 1;
  bool get waitingForLearner => currentLine?.isLearner ?? false;

  void startTalk() {
    step = LessonStep.talk;
    line = -1;
    _confirmedLearnerLines.clear();
    _trackStage(
      'talk',
      talkLinesConfirmed: 0,
      talkLinesTotal: _talkLinesTotal,
    );
    notifyListeners();
  }

  Future<void> _playLine() async {
    final k = line;
    final ok = await audio.play(talkDay.lineAudio(k), speed: slow ? 0.75 : 1.0);
    if (!ok || paused || line != k) return;
    if (!conversation[k].isLearner && !isLastLine) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (!paused && line == k) {
        line++;
        notifyListeners();
        _playLine();
      }
    }
  }

  /// The main button: "Play the conversation", "I said it · Next line", "Continue" or "Finish the lesson".
  void talkMainButton() {
    if (!paused && waitingForLearner && _confirmedLearnerLines.add(line)) {
      _trackStage(
        'talk',
        talkLinesConfirmed: _confirmedLearnerLines.length,
        talkLinesTotal: _talkLinesTotal,
      );
    }
    if (line >= 0 && isLastLine) {
      finish();
      return;
    }
    if (paused) {
      paused = false;
      notifyListeners();
      _playLine();
      return;
    }
    line++;
    notifyListeners();
    _playLine();
  }

  void tapLine(int k) {
    paused = false;
    line = k;
    notifyListeners();
    _playLine();
  }

  void replayLine() {
    if (line < 0) return;
    paused = false;
    notifyListeners();
    _playLine();
  }

  void togglePause() {
    paused = !paused;
    notifyListeners();
    paused ? audio.stop() : _playLine();
  }

  void toggleSlow() {
    slow = !slow;
    notifyListeners();
    if (line >= 0 && !paused) _playLine();
  }

  // ---------- Done ----------
  DailyProgress? progress;

  Future<void> finish() async {
    await audio.stop();
    _trackStage(
      'done',
      talkLinesConfirmed: _confirmedLearnerLines.length,
      talkLinesTotal: _talkLinesTotal,
    );
    progress = await DailyProgress.finish(day.day); // save the moment Talk is finished
    step = LessonStep.done;
    notifyListeners();
  }

  void showMountain() {
    step = LessonStep.mountain;
    notifyListeners();
  }

  @override
  void dispose() {
    audio.stop();
    super.dispose();
  }
}
