import 'dart:convert';
import 'dart:typed_data';

import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/api_service.dart';

class DailyLessonProgress {
  const DailyLessonProgress({
    required this.lastDay,
    this.lastDoneDate,
    required this.streakCount,
  });

  final int lastDay;
  final String? lastDoneDate;
  final int streakCount;

  int get nextDay => lastDay + 1;

  bool get isDoneToday {
    if (lastDoneDate == null || lastDoneDate!.isEmpty) return false;
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return lastDoneDate == today;
  }

  factory DailyLessonProgress.fromJson(Map<String, dynamic> json) {
    return DailyLessonProgress(
      lastDay: (json['last_day'] as num?)?.toInt() ?? 0,
      lastDoneDate: json['last_done_date'] as String?,
      streakCount: (json['streak_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class DailyLessonService {
  final _apiService = locator<ApiService>();

  static const String audioBaseUrl =
      'https://s3.yimaruacademy.com/daily-lesson/audio/';

  Future<DailyLessonProgress> getProgress() async {
    final data = await _apiService.getDailyLessonProgress();
    if (data == null) {
      return const DailyLessonProgress(lastDay: 0, streakCount: 0);
    }
    return DailyLessonProgress.fromJson(data);
  }

  Future<Map<String, dynamic>?> getLessonByDay(int day) async {
    final data = await _apiService.getDailyLesson(day);
    final content = data?['content'];
    if (content is Map) {
      return Map<String, dynamic>.from(content);
    }
    if (content is String && content.isNotEmpty) {
      final jsonStr = content.trimLeft().startsWith('{')
          ? content
          : utf8.decode(base64Decode(content));
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    }
    return null;
  }

  Future<DailyLessonProgress> completeDay({
    required int day,
    required int currentStreak,
  }) async {
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final saved = await _apiService.saveDailyLessonProgress(
      lastDay: day,
      lastDoneDate: today,
      streakCount: currentStreak + 1,
    );
    if (saved == null) {
      return DailyLessonProgress(
        lastDay: day,
        lastDoneDate: today,
        streakCount: currentStreak + 1,
      );
    }
    return DailyLessonProgress.fromJson(saved);
  }

  String audioUrl(String filename) {
    if (filename.startsWith('http')) return filename;
    return '$audioBaseUrl$filename';
  }

  Future<Uint8List?> getAudioBytes(String filename) async {
    final cleanName = filename.split('/').last;
    final bytes = await _apiService.getDailyLessonAudioBytes(cleanName);
    if (bytes == null || bytes.isEmpty) return null;
    return Uint8List.fromList(bytes);
  }

  Future<void> trackEvent({
    required String sessionId,
    required int dayNumber,
    required String stage,
    required bool isReplay,
    String? replayKind,
    int? talkLinesConfirmed,
    int? talkLinesTotal,
  }) async {
    try {
      await _apiService.recordDailyLessonEvent(
        sessionId: sessionId,
        dayNumber: dayNumber,
        stage: stage,
        isReplay: isReplay,
        replayKind: replayKind,
        talkLinesConfirmed: talkLinesConfirmed,
        talkLinesTotal: talkLinesTotal,
      );
    } catch (_) {
      // Never block lesson flow on analytics
    }
  }

  Future<void> trackAttempt({
    required String sessionId,
    required int dayNumber,
    required int questionIndex,
    required String questionType,
    required bool isCorrect,
    String? itemText,
  }) async {
    try {
      await _apiService.recordDailyLessonAttempt(
        sessionId: sessionId,
        dayNumber: dayNumber,
        questionIndex: questionIndex,
        questionType: questionType,
        isCorrect: isCorrect,
        itemText: itemText,
      );
    } catch (_) {
      // Never block lesson flow on analytics
    }
  }
}
