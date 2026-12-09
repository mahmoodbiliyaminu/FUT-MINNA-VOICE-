import 'dart:convert';
import 'dart:typed_data';

enum MessageType { voice, text, image }

class MessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String senderDept;
  final MessageType type;
  final String? text;
  final Uint8List? voiceBytes;
  final DateTime timestamp;
  final int hopCount;
  final String targetId;
  final int durationSeconds;

  const MessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderDept,
    required this.type,
    this.text,
    this.voiceBytes,
    required this.timestamp,
    this.hopCount = 0,
    required this.targetId,
    this.durationSeconds = 0,
  });

  MessageModel copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? senderDept,
    MessageType? type,
    String? text,
    Uint8List? voiceBytes,
    DateTime? timestamp,
    int? hopCount,
    String? targetId,
    int? durationSeconds,
  }) {
    return MessageModel(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderDept: senderDept ?? this.senderDept,
      type: type ?? this.type,
      text: text ?? this.text,
      voiceBytes: voiceBytes ?? this.voiceBytes,
      timestamp: timestamp ?? this.timestamp,
      hopCount: hopCount ?? this.hopCount,
      targetId: targetId ?? this.targetId,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }

  Map<String, dynamic> toJson({bool includeVoiceBytes = false}) {
    return {
      'id': id,
      'senderId': senderId,
      'senderName': senderName,
      'senderDept': senderDept,
      'type': type.name,
      'text': text,
      if (includeVoiceBytes && voiceBytes != null)
        'voiceBase64': base64Encode(voiceBytes!),
      'timestamp': timestamp.toIso8601String(),
      'hopCount': hopCount,
      'targetId': targetId,
      'durationSeconds': durationSeconds,
    };
  }

  factory MessageModel.fromJson(
    Map<String, dynamic> json, {
    Uint8List? decodedVoiceBytes,
  }) {
    final rawType = json['type']?.toString() ?? 'text';
    final parsedType = MessageType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => MessageType.text,
    );

    Uint8List? bytes = decodedVoiceBytes;
    if (bytes == null && json['voiceBase64'] is String) {
      bytes = base64Decode(json['voiceBase64'] as String);
    }

    return MessageModel(
      id: json['id']?.toString() ?? '',
      senderId: json['senderId']?.toString() ?? '',
      senderName: json['senderName']?.toString() ?? 'Student',
      senderDept: json['senderDept']?.toString() ?? 'FUT',
      type: parsedType,
      text: json['text']?.toString(),
      voiceBytes: bytes,
      timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
      hopCount: (json['hopCount'] as num?)?.toInt() ?? 0,
      targetId: json['targetId']?.toString() ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}
