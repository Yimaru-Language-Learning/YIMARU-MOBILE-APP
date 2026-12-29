// Data models for assets/content/lessons.json and timings.json.
// Every field here matches a key in the JSON, so nothing has to be worked out in the app.

class Bilingual {
  final String en;
  final String am;
  const Bilingual(this.en, this.am);
  factory Bilingual.fromJson(Map<String, dynamic> j) => Bilingual(j['en'] as String, j['am'] as String);
}

class Phrase {
  final String en;
  final String am;
  final String picture; // file name in assets/pictures/<picture>.svg
  const Phrase(this.en, this.am, this.picture);
  factory Phrase.fromJson(Map<String, dynamic> j) => Phrase(j['en'], j['am'], j['picture']);
}

class Speaker {
  final String name;
  final String nameAm;
  final String voice;
  final String role;
  const Speaker(this.name, this.nameAm, this.voice, this.role);
  factory Speaker.fromJson(Map<String, dynamic> j) =>
      Speaker(j['name'], j['name_am'], j['voice'], (j['role'] ?? '') as String);
}

class Line {
  final String speaker; // "learner" or a key in Day.speakers
  final String en;
  final String am;
  const Line(this.speaker, this.en, this.am);
  bool get isLearner => speaker == 'learner';
  factory Line.fromJson(Map<String, dynamic> j) => Line(j['speaker'], j['en'], j['am']);
}

/// listen: hear the phrase, choose what you heard · meaning: Amharic shown, choose the English
/// gap: choose the missing word (Amharic shown) · build: tap the words in order · reply: choose what you say back
enum QuestionType { listen, meaning, gap, build, reply }

class Question {
  final QuestionType type;
  final int? fromDay; // set when it comes from an earlier day ("From yesterday")
  final String audio; // the correct sentence, played after answering, e.g. d012_phrase1.mp3 or d012_talk05.mp3
  final String en; // the correct sentence, shown in the feedback
  final String am;
  final String? prompt; // meaning/build: the Amharic · gap: the sentence with ____ · reply: what the other person says
  final String? promptAm; // gap/reply: the Amharic of the prompt
  final String? promptAudio; // reply: the other person's line (plays first)
  final String? speaker; // reply: the other person's name
  final List<String> options; // empty for build
  final int answer; // index in options (-1 for build)
  final List<String> tiles; // build: the words to tap (shuffled, may include 2 that don't belong)
  final List<String> answerTiles; // build: the right words in the right order
  final bool retry; // true when a missed question comes back at the end

  const Question({
    required this.type,
    required this.fromDay,
    required this.audio,
    required this.en,
    required this.am,
    this.prompt,
    this.promptAm,
    this.promptAudio,
    this.speaker,
    this.options = const [],
    this.answer = -1,
    this.tiles = const [],
    this.answerTiles = const [],
    this.retry = false,
  });

  /// The day whose audio this question uses (every file name starts with dNNN).
  int get audioDay => int.parse(audio.substring(1, 4));

  Question asRetry() => Question(
      type: type, fromDay: fromDay, audio: audio, en: en, am: am, prompt: prompt, promptAm: promptAm,
      promptAudio: promptAudio, speaker: speaker, options: options, answer: answer, tiles: tiles,
      answerTiles: answerTiles, retry: true);

  factory Question.fromJson(Map<String, dynamic> j) => Question(
        type: QuestionType.values.byName(j['type']),
        fromDay: j['from_day'],
        audio: j['audio'],
        en: j['en'],
        am: j['am'],
        prompt: j['prompt'],
        promptAm: j['prompt_am'],
        promptAudio: j['prompt_audio'],
        speaker: j['speaker'],
        options: List<String>.from(j['options'] ?? const []),
        answer: j['answer'] ?? -1,
        tiles: List<String>.from(j['tiles'] ?? const []),
        answerTiles: List<String>.from(j['answer_tiles'] ?? const []),
      );
}

enum DayKind { lesson, review, summit }

// ------------------------------------------------------------------ activities
// On some lesson days one of these takes Practice's place (lessons.json "activity"). Everything is ready-made.

/// Match the pairs: an English phrase and its Amharic meaning.
class MatchPair {
  final String en, am, audio;
  final int? fromDay;
  const MatchPair(this.en, this.am, this.audio, this.fromDay);
  factory MatchPair.fromJson(Map<String, dynamic> j) => MatchPair(j['en'], j['am'], j['audio'], j['from_day']);
}

/// Fix the mistake: [tokens] is the sentence with ONE wrong word at index [wrong]; [right] is the correct word.
class FixItem {
  final List<String> tokens;
  final int wrong;
  final String right, en, am, audio, rule;
  final int? fromDay;
  const FixItem(this.tokens, this.wrong, this.right, this.en, this.am, this.audio, this.rule, this.fromDay);
  factory FixItem.fromJson(Map<String, dynamic> j) =>
      FixItem(List<String>.from(j['tokens']), j['wrong'], j['right'], j['en'], j['am'], j['audio'], j['rule'] ?? '', j['from_day']);
}

/// Finish the chat: one message. The learner's messages have [options] + [answer].
class ChatMessage {
  final String speaker, en, am, audio;
  final List<String> options;
  final int answer;
  const ChatMessage(this.speaker, this.en, this.am, this.audio, this.options, this.answer);
  bool get isMine => options.isNotEmpty;
  factory ChatMessage.fromJson(Map<String, dynamic> j) =>
      ChatMessage(j['speaker'], j['en'], j['am'], j['audio'], List<String>.from(j['options'] ?? const []), j['answer'] ?? -1);
}

class Activity {
  final String type; // match | fix | chat
  final List<List<MatchPair>> rounds; // match
  final List<FixItem> items; // fix
  final int fromDay; // chat: the day the conversation comes from
  final Map<String, Speaker> speakers; // chat
  final List<ChatMessage> messages; // chat
  const Activity(this.type, this.rounds, this.items, this.fromDay, this.speakers, this.messages);

  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
        j['type'],
        ((j['rounds'] ?? const []) as List).map((r) => (r as List).map((p) => MatchPair.fromJson(p)).toList()).toList(),
        ((j['items'] ?? const []) as List).map((e) => FixItem.fromJson(e)).toList(),
        j['from_day'] ?? 0,
        ((j['speakers'] ?? const <String, dynamic>{}) as Map<String, dynamic>).map((k, v) => MapEntry(k, Speaker.fromJson(v))),
        ((j['messages'] ?? const []) as List).map((e) => ChatMessage.fromJson(e)).toList(),
      );

  /// How many things the learner answers (the score is out of this).
  int get total => type == 'match' ? rounds.fold(0, (n, r) => n + r.length) : type == 'fix' ? items.length : messages.where((m) => m.isMine).length;
}

/// The line shown when the lesson starts, built from real numbers (phrases, words, lines said, speaking speed…).
class Motivation {
  final String en, am, kind; // kind: welcome | milestone | phrases | words | spoken | talks | minutes | speed
  const Motivation(this.en, this.am, this.kind);
  factory Motivation.fromJson(Map<String, dynamic> j) => Motivation(j['en'], j['am'], j['kind']);
}

class Day {
  final int day;
  final int mountain; // 1, 2 or 3
  final String level;
  final int minutes;
  final DayKind kind;
  final String title;
  final String titleAm;
  final List<Phrase> phrases; // empty on review days
  final Map<String, Speaker> speakers; // empty on review days
  final List<Line> conversation; // empty on review days
  final Bilingual? words; // Amharic saying / encouragement for the done screen
  final Bilingual? challenge; // the real-life task for today
  final List<List<Question>> practiceSets; // pick one at random
  final List<int> talkFromDays; // review days: replay one of these days' conversation
  final Activity? activity; // null = Practice
  final Motivation motivation;
  final String art; // topic picture: assets/art/<art>.svg

  const Day({
    required this.day,
    required this.mountain,
    required this.level,
    required this.minutes,
    required this.kind,
    required this.title,
    required this.titleAm,
    required this.phrases,
    required this.speakers,
    required this.conversation,
    required this.words,
    required this.challenge,
    required this.practiceSets,
    required this.talkFromDays,
    required this.activity,
    required this.motivation,
    required this.art,
  });

  /// Step 2 of the day: practice | match | fix | chat
  String get activityType => activity?.type ?? 'practice';

  /// The day's steps, for the progress bar and the intro tiles.
  List<String> get steps => isReview ? const ['practice', 'talk'] : ['learn', activityType, 'talk'];

  bool get isReview => kind == DayKind.review;

  /// 1..30: the step on the mountain this day takes you to.
  int get step => (day - 1) % 30 + 1;

  String phraseAudio(int index) => 'd${day.toString().padLeft(3, '0')}_phrase${index + 1}.mp3';
  String lineAudio(int index) => 'd${day.toString().padLeft(3, '0')}_talk${(index + 1).toString().padLeft(2, '0')}.mp3';

  factory Day.fromJson(Map<String, dynamic> j) {
    final review = j['kind'] == 'review';
    return Day(
      day: j['day'],
      mountain: j['mountain'],
      level: j['level'],
      minutes: j['minutes'],
      kind: DayKind.values.byName(j['kind']),
      title: j['title'],
      titleAm: j['title_am'],
      phrases: review ? const [] : (j['phrases'] as List).map((e) => Phrase.fromJson(e)).toList(),
      speakers: review
          ? const {}
          : (j['speakers'] as Map<String, dynamic>).map((k, v) => MapEntry(k, Speaker.fromJson(v))),
      conversation: review ? const [] : (j['conversation'] as List).map((e) => Line.fromJson(e)).toList(),
      words: j['words'] == null ? null : Bilingual.fromJson(j['words']),
      challenge: j['challenge'] == null ? null : Bilingual.fromJson(j['challenge']),
      practiceSets: (j['practice_sets'] as List)
          .map((s) => (s as List).map((q) => Question.fromJson(q)).toList())
          .toList(),
      talkFromDays: review ? List<int>.from(j['talk_from_days']) : const [],
      activity: j['activity'] == null ? null : Activity.fromJson(j['activity']),
      motivation: Motivation.fromJson(j['motivation']),
      art: j['art'] ?? 'review',
    );
  }
}

class Mountain {
  final int number;
  final String title;
  final String titleAm;
  final String level;
  final int minutes;
  const Mountain(this.number, this.title, this.titleAm, this.level, this.minutes);
  factory Mountain.fromJson(Map<String, dynamic> j) =>
      Mountain(j['number'], j['title'], j['title_am'], j['level'], j['minutes']);
}

/// All on-screen words of the daily lesson, in English and Amharic (lessons.json "ui_text").
class UiText {
  final Map<String, dynamic> raw;
  const UiText(this.raw);
  Bilingual get(String key) => Bilingual.fromJson(raw[key]);
  Bilingual step(String key) => Bilingual.fromJson(raw['steps'][key]);
  Bilingual questionHelp(QuestionType t) => Bilingual.fromJson(raw['question_help'][t.name]);
  /// activity texts: activity('match', 'title' | 'help' | 'tile')
  Bilingual activity(String type, String key) => Bilingual.fromJson(raw['activities'][type][key]);
}

class Course {
  final List<Day> days;
  final List<Mountain> mountains;
  final UiText text;
  const Course(this.days, this.mountains, this.text);

  Day day(int n) => days.firstWhere((d) => d.day == n, orElse: () => days.first);

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        (j['days'] as List).map((e) => Day.fromJson(e)).toList(),
        (j['mountains'] as List).map((e) => Mountain.fromJson(e)).toList(),
        UiText(j['ui_text']),
      );
}

/// timings.json: for each audio file, its length and when each word is spoken (seconds).
class Timing {
  final double duration;
  final List<List<double>> words; // [start, end] for each word of the text as shown (split on spaces)
  const Timing(this.duration, this.words);
  factory Timing.fromJson(Map<String, dynamic> j) => Timing(
        (j['duration'] as num).toDouble(),
        (j['words'] as List).map((w) => [(w[0] as num).toDouble(), (w[1] as num).toDouble()]).toList(),
      );

  /// Which word is being spoken at [seconds] of playback (-1 when none).
  int wordAt(double seconds) {
    for (var i = 0; i < words.length; i++) {
      if (seconds >= words[i][0] && seconds < words[i][1] + 0.05) return i;
    }
    return -1;
  }
}
