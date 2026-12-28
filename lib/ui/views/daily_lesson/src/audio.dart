import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:yimaru_app/app/app.locator.dart';
import 'package:yimaru_app/services/daily_lesson_service.dart';
import 'content.dart';
import 'models.dart';

/// Plays one lesson MP3 at a time and reports which word is being spoken.
class LessonAudio {
  final _service = locator<DailyLessonService>();
  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _fx = AudioPlayer();
  Map<String, Timing> _timings = const {};
  int _token = 0;
  bool _playing = false;

  /// The index of the word being spoken right now (-1 = none). Widgets listen to this.
  final StreamController<int> _word = StreamController<int>.broadcast();
  Stream<int> get wordStream => _word.stream;
  String? currentFile;

  Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
          android: AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: false,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
    } catch (_) {}

    _timings = await Content.timings();
    _player.onPositionChanged.listen((pos) {
      final t = currentFile == null ? null : _timings[currentFile!];
      if (t != null && _playing) {
        _word.add(t.wordAt(pos.inMilliseconds / 1000));
      }
    });
    _player.onPlayerStateChanged.listen((state) {
      _playing = state == PlayerState.playing;
    });
  }

  Future<File?> _getCachedAudioFile(String file) async {
    final dir = await getTemporaryDirectory();
    final cleanName = file.split('/').last;
    final cached = File('${dir.path}/daily_lesson_$cleanName');
    if (await cached.exists() && await cached.length() > 0) {
      return cached;
    }
    final bytes = await _service.getAudioBytes(file);
    if (bytes == null || bytes.isEmpty) return null;
    await cached.writeAsBytes(bytes, flush: true);
    return cached;
  }

  /// Plays [file] (e.g. "d012_phrase1.mp3"). [speed] 0.75 = the "Slower" button.
  Future<bool> play(String file, {double speed = 1.0}) async {
    await stop();
    final my = _token;
    currentFile = file;
    try {
      final cachedFile = await _getCachedAudioFile(file);
      if (cachedFile != null && my == _token) {
        final completer = Completer<void>();
        final sub = _player.onPlayerComplete.listen((_) {
          if (!completer.isCompleted) completer.complete();
        });
        try {
          await _player.play(DeviceFileSource(cachedFile.path));
          if (speed != 1.0) {
            await _player.setPlaybackRate(speed);
          }
          await completer.future.timeout(
            const Duration(seconds: 30),
            onTimeout: () {},
          );
        } finally {
          await sub.cancel();
        }
      }
    } catch (_) {
      // Carry on without audio rather than blocking the lesson
    }
    final finished = my == _token;
    if (finished) _word.add(-1);
    return finished;
  }

  Future<void> feedback(bool right) async {
    try {
      if (right) {
        await HapticFeedback.lightImpact();
      } else {
        await HapticFeedback.heavyImpact();
      }
      await _fx.stop();
      await _fx.play(
        AssetSource('daily_lesson/sounds/${right ? 'right' : 'wrong'}.mp3'),
      );
      await _fx.onPlayerComplete.first.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    _token++;
    _playing = false;
    _word.add(-1);
    try {
      await _player.stop();
    } catch (_) {}
  }

  void dispose() {
    _player.dispose();
    _fx.dispose();
    _word.close();
  }
}
