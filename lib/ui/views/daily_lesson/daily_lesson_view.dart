import 'dart:ui';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:uuid/uuid.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/daily_lesson_service.dart';
import 'package:yimaru_app/ui/common/app_colors.dart';

enum _LessonStage { intro, learn, practice, talk, done }

class DailyLessonView extends StatefulWidget {
  const DailyLessonView({
    super.key,
    required this.day,
    required this.currentStreak,
    this.isReplay = false,
  });

  final int day;
  final int currentStreak;
  final bool isReplay;

  @override
  State<DailyLessonView> createState() => _DailyLessonViewState();
}

class _DailyLessonViewState extends State<DailyLessonView> {
  final _service = locator<DailyLessonService>();
  final _player = AudioPlayer();
  final _fxPlayer = AudioPlayer();
  late final String _sessionId = const Uuid().v4();

  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _lesson;
  _LessonStage _stage = _LessonStage.intro;

  // Practice state
  int _questionIndex = 0;
  int? _selectedOption;
  bool _checked = false;
  bool _isBuildCorrect = false;
  int _scoreRight = 0;
  final List<int> _pickedTileIndices = [];

  // Talk state
  int _talkIndex = 0;
  bool _isSlow = false;

  @override
  void initState() {
    super.initState();
    _loadLesson();
  }

  @override
  void dispose() {
    _player.dispose();
    _fxPlayer.dispose();
    super.dispose();
  }

  String get _dayPrefix => 'd${widget.day.toString().padLeft(3, '0')}';

  Future<void> _loadLesson() async {
    try {
      final lesson = await _service.getLessonByDay(widget.day);
      if (!mounted) return;
      if (lesson == null) {
        setState(() {
          _error = 'Lesson not found for Day ${widget.day}';
          _loading = false;
        });
        return;
      }
      setState(() {
        _lesson = lesson;
        _loading = false;
      });
      _trackStage('intro');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            "Couldn't load today's lesson. Please check your internet connection and try again.";
        _loading = false;
      });
    }
  }

  Future<void> _playAudio(String? filename, {double rate = 1.0}) async {
    if (filename == null || filename.isEmpty) return;
    try {
      await _player.stop();
      final bytes = await _service.getAudioBytes(filename);
      if (bytes != null) {
        await _player.setPlaybackRate(rate);
        await _player.play(BytesSource(bytes));
      }
    } catch (_) {
      // Keep UI responsive if audio fails
    }
  }

  Future<void> _playChime(bool right) async {
    try {
      await _fxPlayer.stop();
      await _fxPlayer.play(
        AssetSource('daily_lesson/sounds/${right ? 'right' : 'wrong'}.mp3'),
      );
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _phrases {
    final raw = _lesson?['phrases'] as List?;
    if (raw == null) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  List<Map<String, dynamic>> get _questions {
    final sets = _lesson?['practice_sets'] as List?;
    if (sets == null || sets.isEmpty) return [];
    final firstSet = sets.first;
    if (firstSet is List) {
      return firstSet
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (firstSet is Map && firstSet['questions'] is List) {
      return (firstSet['questions'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  List<Map<String, dynamic>> get _talkLines {
    final conv = _lesson?['conversation'];
    if (conv is List) {
      return conv
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    final talk = _lesson?['talk'];
    if (talk is Map && talk['lines'] is List) {
      return (talk['lines'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  String _speakerDisplayName(String speakerKey) {
    final speakers = _lesson?['speakers'];
    if (speakers is Map && speakers[speakerKey] is Map) {
      final name = speakers[speakerKey]['name']?.toString();
      if (name != null && name.isNotEmpty) return name;
    }
    if (speakerKey.toLowerCase() == 'learner') return 'You';
    return speakerKey;
  }

  String _phraseAudioFile(Map<String, dynamic> phrase, int index) {
    final explicit = phrase['audio']?.toString();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return '${_dayPrefix}_phrase${index + 1}.mp3';
  }

  String _talkAudioFile(Map<String, dynamic> line, int index) {
    final explicit = line['audio']?.toString();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return '${_dayPrefix}_talk${(index + 1).toString().padLeft(2, '0')}.mp3';
  }

  void _trackStage(String stage) {
    _service.trackEvent(
      sessionId: _sessionId,
      dayNumber: widget.day,
      stage: stage,
      isReplay: widget.isReplay,
    );
  }

  Future<void> _finishLesson() async {
    _trackStage('done');
    if (!widget.isReplay) {
      await _service.completeDay(
        day: widget.day,
        currentStreak: widget.currentStreak,
      );
    }
    if (!mounted) return;
    setState(() => _stage = _LessonStage.done);
  }

  int get _stepNumber => switch (_stage) {
        _LessonStage.learn => 1,
        _LessonStage.practice => 2,
        _LessonStage.talk => 3,
        _ => 0,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.wifi_off_rounded,
                            size: 56,
                            color: AppColors.magenta38.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Connection problem',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.neutral14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.neutral14.withValues(alpha: 0.7),
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _error = null;
                                _loading = true;
                              });
                              _loadLesson();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.magenta38,
                              foregroundColor: kcWhite,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      if (_stage != _LessonStage.done) _buildTopBar(),
                      Expanded(
                        child: switch (_stage) {
                          _LessonStage.intro => _buildIntro(),
                          _LessonStage.learn => _buildLearn(),
                          _LessonStage.practice => _buildPractice(),
                          _LessonStage.talk => _buildTalk(),
                          _LessonStage.done => _buildDone(),
                        },
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildTopBar() {
    final step = _stepNumber;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: AppColors.neutral14),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          if (step > 0) ...[
            Expanded(
              child: Row(
                children: List.generate(3, (i) {
                  final active = i + 1 <= step;
                  return Expanded(
                    child: Container(
                      height: 6,
                      margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.magenta38
                            : AppColors.neutral14.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$step/3',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.neutral14.withValues(alpha: 0.6),
              ),
            ),
          ] else ...[
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFAD269),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Day ${widget.day}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2B1228),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIntro() {
    final titleEn =
        (_lesson?['title'] ?? _lesson?['title_en'] ?? 'Daily Lesson').toString();
    final titleAm = (_lesson?['title_am'] ?? '').toString();
    final art = (_lesson?['art'] ?? 'house').toString();
    final minutes = (_lesson?['minutes'] ?? 7).toString();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7B196D), Color(0xFF9A288D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Today's lesson • $minutes min",
                  style: TextStyle(
                    color: kcWhite.withValues(alpha: 0.85),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  titleEn,
                  style: const TextStyle(
                    color: kcWhite,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (titleAm.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    titleAm,
                    style: TextStyle(
                      color: kcWhite.withValues(alpha: 0.85),
                      fontSize: 14,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Center(
                  child: SvgPicture.asset(
                    'assets/daily_lesson/art/$art.svg',
                    height: 96,
                    placeholderBuilder: (_) => const Icon(
                      Icons.local_cafe_rounded,
                      size: 72,
                      color: Color(0xFFFAD269),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: kcWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.neutral14.withValues(alpha: 0.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'What you will do',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.neutral14,
                  ),
                ),
                const SizedBox(height: 10),
                Text('1. Learn ${_phrases.length} phrases'),
                const SizedBox(height: 6),
                Text('2. Practise ${_questions.length} quick questions'),
                const SizedBox(height: 6),
                const Text('3. Talk: read your lines out loud'),
              ],
            ),
          ),
          const Spacer(),
          ElevatedButton(
            onPressed: () {
              if (_phrases.isNotEmpty) {
                setState(() => _stage = _LessonStage.learn);
                _trackStage('learn');
              } else if (_questions.isNotEmpty) {
                setState(() => _stage = _LessonStage.practice);
                _trackStage('practice');
              } else {
                setState(() => _stage = _LessonStage.talk);
                _trackStage('talk');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.magenta38,
              foregroundColor: kcWhite,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Start lesson',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLearn() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Step 1 • Words & Phrases',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF9A5A00),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap the speaker to listen',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral14,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView.separated(
              itemCount: _phrases.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final p = _phrases[index];
                final en = (p['en'] ?? '').toString();
                final am = (p['am'] ?? '').toString();
                final picture = p['picture']?.toString();
                final audioFile = _phraseAudioFile(p, index);

                return InkWell(
                  onTap: () => _playAudio(audioFile),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFFAD269).withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (picture != null && picture.isNotEmpty) ...[
                          Container(
                            width: 48,
                            height: 48,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: kcWhite,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: SvgPicture.asset(
                              'assets/daily_lesson/pictures/$picture.svg',
                              placeholderBuilder: (_) => const Icon(
                                Icons.record_voice_over_rounded,
                                color: AppColors.magenta38,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                en,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.neutral14,
                                ),
                              ),
                              if (am.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  am,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.neutral14
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: AppColors.magenta38,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.volume_up_rounded,
                            color: kcWhite,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              if (_questions.isNotEmpty) {
                setState(() => _stage = _LessonStage.practice);
                _trackStage('practice');
              } else if (_talkLines.isNotEmpty) {
                setState(() => _stage = _LessonStage.talk);
                _trackStage('talk');
              } else {
                _finishLesson();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.magenta38,
              foregroundColor: kcWhite,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Continue to Practice',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPractice() {
    if (_questionIndex >= _questions.length) {
      return Center(
        child: ElevatedButton(
          onPressed: () => setState(() => _stage = _LessonStage.talk),
          child: const Text('Continue to Talk'),
        ),
      );
    }

    final q = _questions[_questionIndex];
    final qType = (q['type'] ?? 'meaning').toString();
    final isListen = qType == 'listen';
    final isBuild = qType == 'build';
    final prompt = (q['prompt'] ?? '').toString();
    final promptAm = (q['prompt_am'] ?? '').toString();
    final audioFile = (q['prompt_audio'] ?? q['audio'])?.toString();
    final options =
        (q['options'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final answer = (q['answer'] as num?)?.toInt() ?? 0;

    final tiles =
        (q['tiles'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final answerTiles =
        (q['answer_tiles'] as List?)?.map((e) => e.toString()).toList() ?? [];

    final bool isRight = isBuild ? _isBuildCorrect : (_selectedOption == answer);
    final String correctAnswerText = isBuild
        ? answerTiles.join(' ')
        : (answer >= 0 && answer < options.length ? options[answer] : '');

    final String heading = switch (qType) {
      'listen' => 'Listen and choose what you heard',
      'build' => 'Put the words in order',
      'gap' => 'Choose the missing word',
      'reply' => 'What would you reply?',
      _ => 'Choose the right answer',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Step 2 • Practice (${_questionIndex + 1}/${_questions.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D7A4C),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral14,
                  ),
                ),
                const SizedBox(height: 16),
                if (isListen || (qType == 'reply' && audioFile != null)) ...[
                  InkWell(
                    onTap: () => _playAudio(audioFile),
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFFAD269).withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.magenta38,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.volume_up_rounded,
                              color: kcWhite,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              prompt.isNotEmpty ? prompt : 'Tap to listen',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.neutral14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else if (prompt.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFFAD269).withValues(alpha: 0.6),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prompt,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.neutral14,
                          ),
                        ),
                        if (promptAm.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            promptAm,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.neutral14.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (isBuild) ...[
                  Container(
                    constraints: const BoxConstraints(minHeight: 72),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kcWhite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.neutral14.withValues(alpha: 0.14),
                      ),
                    ),
                    child: _pickedTileIndices.isEmpty
                        ? Center(
                            child: Text(
                              'Tap words below to build the sentence',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppColors.neutral14.withValues(alpha: 0.45),
                              ),
                            ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _pickedTileIndices.map((tileIdx) {
                              return ActionChip(
                                label: Text(
                                  tiles[tileIdx],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.neutral14,
                                  ),
                                ),
                                backgroundColor: const Color(0xFFF6ECF5),
                                side: const BorderSide(color: AppColors.magenta38),
                                onPressed: _checked
                                    ? null
                                    : () => setState(
                                          () => _pickedTileIndices.remove(tileIdx),
                                        ),
                              );
                            }).toList(),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(tiles.length, (i) {
                      final used = _pickedTileIndices.contains(i);
                      return ActionChip(
                        label: Text(
                          tiles[i],
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: used
                                ? AppColors.neutral14.withValues(alpha: 0.3)
                                : AppColors.neutral14,
                          ),
                        ),
                        backgroundColor: used
                            ? AppColors.neutral14.withValues(alpha: 0.05)
                            : kcWhite,
                        onPressed: (_checked || used)
                            ? null
                            : () => setState(() => _pickedTileIndices.add(i)),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  if (!_checked)
                    ElevatedButton(
                      onPressed: _pickedTileIndices.length == tiles.length
                          ? () {
                              final built = _pickedTileIndices
                                  .map((idx) => tiles[idx])
                                  .join(' ');
                              final correct = built == answerTiles.join(' ');
                              setState(() {
                                _isBuildCorrect = correct;
                                _checked = true;
                                if (correct) _scoreRight++;
                              });
                              _playChime(correct);
                              _service.trackAttempt(
                                sessionId: _sessionId,
                                dayNumber: widget.day,
                                questionIndex: _questionIndex,
                                questionType: qType,
                                isCorrect: correct,
                              );
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.magenta38,
                        foregroundColor: kcWhite,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Check',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                ] else ...[
                  ...List.generate(options.length, (i) {
                    final isSelected = _selectedOption == i;
                    final isCorrectOption = i == answer;
                    Color bg = kcWhite;
                    Color border = AppColors.neutral14.withValues(alpha: 0.12);
                    if (_checked) {
                      if (isCorrectOption) {
                        bg = const Color(0xFFD9F7E6);
                        border = const Color(0xFF2CB567);
                      } else if (isSelected) {
                        bg = const Color(0xFFFFE5E5);
                        border = const Color(0xFFE53935);
                      }
                    } else if (isSelected) {
                      bg = const Color(0xFFF6ECF5);
                      border = AppColors.magenta38;
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        onTap: _checked
                            ? null
                            : () {
                                final correct = i == answer;
                                setState(() {
                                  _selectedOption = i;
                                  _checked = true;
                                  if (correct) _scoreRight++;
                                });
                                _playChime(correct);
                                _service.trackAttempt(
                                  sessionId: _sessionId,
                                  dayNumber: widget.day,
                                  questionIndex: _questionIndex,
                                  questionType: qType,
                                  isCorrect: correct,
                                );
                              },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border, width: 1.5),
                          ),
                          child: Text(
                            options[i],
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.neutral14,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
        if (_checked)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            decoration: BoxDecoration(
              color: isRight
                  ? const Color(0xFFE3F7EC)
                  : const Color(0xFFFFEBEB),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SvgPicture.asset(
                      'assets/daily_lesson/yimi/${isRight ? 'yay' : 'oops'}.svg',
                      height: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRight ? 'Correct! • ትክክል!' : 'Not quite • ልክ አይደለም',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isRight
                                  ? const Color(0xFF1B6E42)
                                  : const Color(0xFFB71C1C),
                            ),
                          ),
                          if (!isRight && correctAnswerText.isNotEmpty)
                            Text(
                              'Answer: $correctAnswerText',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.neutral14,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    if (_questionIndex + 1 < _questions.length) {
                      setState(() {
                        _questionIndex++;
                        _selectedOption = null;
                        _pickedTileIndices.clear();
                        _isBuildCorrect = false;
                        _checked = false;
                      });
                    } else if (_talkLines.isNotEmpty) {
                      setState(() => _stage = _LessonStage.talk);
                      _trackStage('talk');
                    } else {
                      _finishLesson();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isRight
                        ? const Color(0xFF2CB567)
                        : const Color(0xFFE53935),
                    foregroundColor: kcWhite,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTalk() {
    final currentLine =
        _talkIndex < _talkLines.length ? _talkLines[_talkIndex] : null;
    final currentSpeaker = (currentLine?['speaker'] ?? '').toString();
    final isYourTurn = currentSpeaker.toLowerCase() == 'learner' ||
        currentSpeaker.toLowerCase() == 'you';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Step 3 • Talk',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF9A288D),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Listen and read your lines out loud',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral14,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: ListView.separated(
                itemCount: _talkLines.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, index) {
                  final line = _talkLines[index];
                  final speakerKey = (line['speaker'] ?? '').toString();
                  final speaker = _speakerDisplayName(speakerKey);
                  final en = (line['en'] ?? '').toString();
                  final isYou = speakerKey.toLowerCase() == 'learner' ||
                      speakerKey.toLowerCase() == 'you';
                  final isCurrent = index == _talkIndex;
                  final isUpcoming = index > _talkIndex;
                  final audioFile = _talkAudioFile(line, index);

                  Widget content = Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isYou && isCurrent
                          ? const Color(0xFFFFF3CC)
                          : kcWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCurrent
                            ? AppColors.magenta38
                            : AppColors.neutral14.withValues(alpha: 0.08),
                        width: isCurrent ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                speaker,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.magenta38,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                en,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.neutral14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() => _talkIndex = index);
                            _playAudio(
                              audioFile,
                              rate: _isSlow ? 0.75 : 1.0,
                            );
                          },
                          icon: const Icon(
                            Icons.volume_up_rounded,
                            color: AppColors.magenta38,
                          ),
                        ),
                      ],
                    ),
                  );

                  if (isUpcoming) {
                    content = ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                      child: content,
                    );
                  }

                  return content;
                },
              ),
            ),
          ),
          if (isYourTurn) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3CC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.mic_rounded, color: AppColors.magenta38, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Your turn: say it out loud',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral14,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() => _isSlow = !_isSlow),
                icon: const Icon(Icons.speed_rounded, size: 16),
                label: Text(_isSlow ? 'Slow (0.75x)' : 'Normal'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1D7A4C),
                  side: const BorderSide(color: Color(0xFF2CB567)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: currentLine == null
                    ? null
                    : () => _playAudio(
                          _talkAudioFile(currentLine, _talkIndex),
                          rate: _isSlow ? 0.75 : 1.0,
                        ),
                icon: const Icon(Icons.replay_rounded, size: 16),
                label: const Text('Replay'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFD97706),
                  side: const BorderSide(color: Color(0xFFF79400)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () {
              if (_talkIndex + 1 < _talkLines.length) {
                final nextIdx = _talkIndex + 1;
                setState(() => _talkIndex = nextIdx);
                _playAudio(
                  _talkAudioFile(_talkLines[nextIdx], nextIdx),
                  rate: _isSlow ? 0.75 : 1.0,
                );
              } else {
                _finishLesson();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.magenta38,
              foregroundColor: kcWhite,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              _talkIndex + 1 < _talkLines.length
                  ? (isYourTurn ? 'I said it' : 'Next line')
                  : 'Finish practice',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDone() {
    final newStreak =
        widget.isReplay ? widget.currentStreak : widget.currentStreak + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF7B196D), Color(0xFF9A288D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Column(
            children: [
              SvgPicture.asset(
                'assets/daily_lesson/yimi/streak.svg',
                height: 110,
              ),
              const SizedBox(height: 12),
              Text(
                '$newStreak day streak!',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: kcWhite,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Practice done • የዛሬው ትምህርት ተጠናቋል',
                style: TextStyle(
                  fontSize: 13.5,
                  color: kcWhite.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Expanded(
                child: _StatChip(
                  value: '${_phrases.length}',
                  label: 'phrases',
                  color: const Color(0xFFFFF3CC),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  value: '$_scoreRight/${_questions.length}',
                  label: 'practice',
                  color: const Color(0xFFE3F7EC),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatChip(
                  value: '${_talkLines.length}',
                  label: 'talk lines',
                  color: const Color(0xFFF6ECF5),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.magenta38,
              foregroundColor: kcWhite,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Back home',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral14,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.neutral14.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
