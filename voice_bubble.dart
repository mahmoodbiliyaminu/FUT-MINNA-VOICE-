import 'dart:math';
import 'package:flutter/material.dart';
import '../models/message_model.dart';
import '../services/audio_service.dart';

class VoiceBubble extends StatefulWidget {
  final MessageModel message;
  final bool isMe;

  const VoiceBubble({
    super.key,
    required this.message,
    required this.isMe,
  });

  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  static const Color _futGreen = Color(0xFF006400);
  late final List<double> _waveformBars;

  @override
  void initState() {
    super.initState();
    _waveformBars = _generate15Bars(widget.message.id);
    AudioService.instance.addListener(_onAudioChanged);
  }

  @override
  void dispose() {
    AudioService.instance.removeListener(_onAudioChanged);
    super.dispose();
  }

  void _onAudioChanged() {
    if (mounted) setState(() {});
  }

  List<double> _generate15Bars(String seedId) {
    final seed = seedId.codeUnits.fold<int>(17, (acc, c) => acc * 31 + c);
    final rng = Random(seed);
    return List<double>.generate(15, (i) {
      final envelope = sin((i + 1) / 16 * pi);
      return (0.28 + rng.nextDouble() * 0.72 * (0.55 + envelope * 0.45))
          .clamp(0.25, 1.0);
    });
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _formatSizeKb() {
    final byteLen = widget.message.voiceBytes?.length ?? 0;
    final kb = byteLen / 1024;
    return '${kb.toStringAsFixed(1)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final audio = AudioService.instance;
    final isCurrent = audio.playingMessageId == widget.message.id;
    final isPlaying = isCurrent && audio.isPlaying;

    double progress = 0.0;
    if (isCurrent && audio.playbackDuration.inMilliseconds > 0) {
      progress = (audio.playbackPosition.inMilliseconds /
              audio.playbackDuration.inMilliseconds)
          .clamp(0.0, 1.0);
    }

    final activeBarIndex = (progress * 15).floor();
    final bubbleColor =
        widget.isMe ? const Color(0xFFDCF8C6) : Colors.white;

    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 285),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(widget.isMe ? 14 : 4),
            bottomRight: Radius.circular(widget.isMe ? 4 : 14),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.isMe)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${widget.message.senderName} (${widget.message.senderDept})',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _futGreen,
                  ),
                ),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () {
                    final bytes = widget.message.voiceBytes;
                    if (bytes != null && bytes.isNotEmpty) {
                      audio.playVoice(bytes, messageId: widget.message.id);
                    }
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: _futGreen,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 30,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(15, (index) {
                        final isPlayed = isCurrent && index <= activeBarIndex;
                        return Container(
                          width: 3.5,
                          height: 28 * _waveformBars[index],
                          decoration: BoxDecoration(
                            color: isPlayed
                                ? _futGreen
                                : _futGreen.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatSizeKb(),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatTime(widget.message.timestamp),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            if (widget.message.hopCount > 0) ...[
              const SizedBox(height: 3),
              Text(
                'Via ${widget.message.hopCount} ${widget.message.hopCount == 1 ? 'hop' : 'hops'} • Mesh',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _futGreen,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
