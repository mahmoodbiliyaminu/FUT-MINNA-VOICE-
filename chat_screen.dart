import 'dart:async';
import 'package:flutter/material.dart';
import '../models/message_model.dart';
import '../models/user_profile.dart';
import '../services/audio_service.dart';
import '../services/mesh_service.dart';
import '../widgets/voice_bubble.dart';

class ChatScreen extends StatefulWidget {
  final UserProfile profile;
  final String targetId;
  final String targetName;
  final String? subtitle;
  final List<MessageModel> initialMessages;
  final void Function(MessageModel message)? onMessageAdded;

  const ChatScreen({
    super.key,
    required this.profile,
    required this.targetId,
    required this.targetName,
    this.subtitle,
    this.initialMessages = const [],
    this.onMessageAdded,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const Color _futGreen = Color(0xFF006400);
  static const Color _whatsAppBg = Color(0xFFECE5DD);

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<MessageModel> _messages = [];

  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  @override
  void initState() {
    super.initState();
    _messages.addAll(widget.initialMessages);

    final prevHandler = MeshService.instance.onMessageReceived;
    MeshService.instance.onMessageReceived = (incoming) {
      prevHandler?.call(incoming);
      final matchesChat = incoming.targetId == widget.targetId ||
          incoming.senderId == widget.targetId;
      if (matchesChat && mounted) {
        setState(() => _messages.add(incoming));
        _scrollToBottom();
      }
    };
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();

    final sent = await MeshService.instance.sendTextMessage(
      targetId: widget.targetId,
      text: text,
      targetName: widget.targetName,
    );

    if (!mounted) return;
    setState(() => _messages.add(sent));
    widget.onMessageAdded?.call(sent);
    _scrollToBottom();
  }

  Future<void> _startVoiceRecording() async {
    final started = await AudioService.instance.startRecording();
    if (!started || !mounted) return;

    setState(() {
      _isRecording = true;
      _recordSeconds = 0;
    });

    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_recordSeconds >= MeshService.maxVoiceSeconds) {
        _finishAndSendVoice();
        return;
      }
      setState(() => _recordSeconds += 1);
    });
  }

  Future<void> _finishAndSendVoice() async {
    _recordTimer?.cancel();
    if (!_isRecording) return;

    final duration = _recordSeconds;
    setState(() => _isRecording = false);

    final bytes = await AudioService.instance.stopRecording();
    if (bytes == null || bytes.isEmpty || !mounted) return;

    final sent = await MeshService.instance.sendVoiceNote(
      targetId: widget.targetId,
      voiceBytes: bytes,
      targetName: widget.targetName,
      durationSeconds: duration,
    );

    if (!mounted) return;
    setState(() => _messages.add(sent));
    widget.onMessageAdded?.call(sent);
    _scrollToBottom();
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTimer?.cancel();
    await AudioService.instance.cancelRecording();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });
  }

  String _formatRecordingClock(int secs) {
    final mm = (secs ~/ 60).toString();
    final ss = (secs % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _whatsAppBg,
      appBar: AppBar(
        backgroundColor: _futGreen,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.targetName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Yellow Offline Banner
          Container(
            width: double.infinity,
            color: const Color(0xFFFFF3CD),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            child: const Text(
              'OFFLINE MODE • No Data • No Airtime',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF856404),
              ),
            ),
          ),

          // Message List
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Text(
                      'Hold the mic button to record a voice note\n(up to 60 seconds, sent via local mesh).',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isMe = msg.senderId == widget.profile.matricNo;

                      if (msg.type == MessageType.voice) {
                        return VoiceBubble(message: msg, isMe: isMe);
                      }

                      final hh = msg.timestamp.hour.toString().padLeft(2, '0');
                      final mm = msg.timestamp.minute.toString().padLeft(2, '0');

                      return Align(
                        alignment:
                            isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 10,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          constraints: const BoxConstraints(maxWidth: 280),
                          decoration: BoxDecoration(
                            color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMe)
                                Text(
                                  '${msg.senderName} (${msg.senderDept})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: _futGreen,
                                  ),
                                ),
                              Text(
                                msg.text ?? '',
                                style: const TextStyle(fontSize: 15),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$hh:$mm',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  if (msg.hopCount > 0) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      'Via ${msg.hopCount} ${msg.hopCount == 1 ? 'hop' : 'hops'} • Mesh',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: _futGreen,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Recording Overlay Bar OR Input Bar
          SafeArea(
            top: false,
            child: _isRecording
                ? Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.mic, color: Colors.red),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Recording... ${_formatRecordingClock(_recordSeconds)} / 1:00',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.red,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _cancelVoiceRecording,
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: _finishAndSendVoice,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _futGreen,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Send'),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            onSubmitted: (_) => _sendText(),
                            decoration: InputDecoration(
                              hintText: 'Type offline message...',
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        CircleAvatar(
                          backgroundColor: _futGreen,
                          child: IconButton(
                            icon: const Icon(Icons.send, color: Colors.white),
                            onPressed: _sendText,
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onLongPressStart: (_) => _startVoiceRecording(),
                          onLongPressEnd: (_) => _finishAndSendVoice(),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: _futGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.mic,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
