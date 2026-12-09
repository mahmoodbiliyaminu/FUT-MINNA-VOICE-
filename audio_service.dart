import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioService extends ChangeNotifier {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const int maxVoiceSeconds = 60;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _isRecording = false;
  String? _currentRecordingPath;
  String? _playingMessageId;
  bool _isPlaying = false;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackDuration = Duration.zero;

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;

  bool get isRecording => _isRecording;
  String? get playingMessageId => _playingMessageId;
  bool get isPlaying => _isPlaying;
  Duration get playbackPosition => _playbackPosition;
  Duration get playbackDuration => _playbackDuration;

  Future<void> init() async {
    _playerStateSub ??= _player.playerStateStream.listen((state) {
      _isPlaying = state.playing;
      if (state.processingState == ProcessingState.completed) {
        _isPlaying = false;
        _playingMessageId = null;
        _playbackPosition = Duration.zero;
      }
      notifyListeners();
    });

    _positionSub ??= _player.positionStream.listen((pos) {
      _playbackPosition = pos;
      notifyListeners();
    });

    _durationSub ??= _player.durationStream.listen((dur) {
      if (dur != null) {
        _playbackDuration = dur;
        notifyListeners();
      }
    });
  }

  /// Starts AAC-LC voice recording at 64 kbps, 16 kHz mono (compact for mesh).
  Future<bool> startRecording() async {
    if (_isRecording) return false;
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) return false;

    await stopPlayback();

    final tempDir = await getTemporaryDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    _currentRecordingPath = '${tempDir.path}/fut_voice_$timestamp.m4a';

    const config = RecordConfig(
      encoder: AudioEncoder.aacLc,
      bitRate: 64000,
      sampleRate: 16000,
      numChannels: 1,
    );

    await _recorder.start(config, path: _currentRecordingPath!);
    _isRecording = true;
    notifyListeners();
    return true;
  }

  /// Stops recording and returns raw AAC-LC bytes as Uint8List.
  Future<Uint8List?> stopRecording() async {
    if (!_isRecording) return null;

    final path = await _recorder.stop();
    _isRecording = false;
    notifyListeners();

    final targetPath = path ?? _currentRecordingPath;
    _currentRecordingPath = null;
    if (targetPath == null) return null;

    final file = File(targetPath);
    if (!await file.exists()) return null;

    final bytes = await file.readAsBytes();
    try {
      await file.delete();
    } catch (_) {}
    return bytes;
  }

  Future<void> cancelRecording() async {
    if (!_isRecording) return;
    final path = await _recorder.stop();
    _isRecording = false;
    notifyListeners();

    final targetPath = path ?? _currentRecordingPath;
    _currentRecordingPath = null;
    if (targetPath != null) {
      final file = File(targetPath);
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
  }

  /// Plays received or sent voice bytes using just_audio.
  Future<void> playVoice(
    Uint8List bytes, {
    required String messageId,
  }) async {
    await init();

    if (_playingMessageId == messageId && _isPlaying) {
      await _player.pause();
      return;
    }

    if (_playingMessageId == messageId && !_isPlaying) {
      await _player.play();
      return;
    }

    await _player.stop();
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/play_$messageId.m4a');
    await tempFile.writeAsBytes(bytes, flush: true);

    _playingMessageId = messageId;
    await _player.setFilePath(tempFile.path);
    await _player.play();
    notifyListeners();
  }

  Future<void> stopPlayback() async {
    if (_playingMessageId != null || _isPlaying) {
      await _player.stop();
      _playingMessageId = null;
      _isPlaying = false;
      _playbackPosition = Duration.zero;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }
}
