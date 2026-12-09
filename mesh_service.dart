import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_nearby_connections/flutter_nearby_connections.dart';
import 'package:multipeer_connectivity/multipeer_connectivity.dart';
import 'package:uuid/uuid.dart';

import '../models/message_model.dart';
import '../models/peer_model.dart';

/// Unified dual-engine offline mesh service for FUT Minna Voice.
///
/// - Android: `flutter_nearby_connections` with `Strategy.P2P_CLUSTER`
/// - iOS: `multipeer_connectivity` (`MCNearbyServiceAdvertiser` + `MCNearbyServiceBrowser`)
/// - Routing: Direct delivery when connected, otherwise Store-and-Forward
///   broadcast up to [maxHops] (5 hops) with packet deduplication.
class MeshService {
  MeshService._();
  static final MeshService instance = MeshService._();

  static const String serviceType = 'fut-minna-voice';
  static const int maxHops = 5;
  static const int maxVoiceSeconds = 60;

  final Uuid _uuid = const Uuid();

  // Identity
  String _myId = '';
  String _myName = '';
  String _myDept = '';
  bool _isInitialized = false;
  bool _isMeshActive = false;

  // Dual-engine instances
  NearbyService? _nearbyService;
  MultipeerConnectivity? _multipeer;

  // Subscriptions
  StreamSubscription? _androidStateSub;
  StreamSubscription? _androidDataSub;
  StreamSubscription? _iosPeerSub;
  StreamSubscription? _iosDataSub;
  StreamSubscription? _iosInviteSub;

  // Connected & discovered peers
  final Map<String, PeerModel> _peers = {};

  // Store-and-Forward deduplication and pending relay buffer
  final Set<String> _seenMessageIds = {};
  final List<Map<String, dynamic>> _relayBuffer = [];

  // Public callbacks exposed to UI
  void Function(MessageModel message)? onMessageReceived;
  void Function(List<PeerModel> peers)? onPeersUpdated;
  void Function(bool isActive)? onMeshStateChanged;

  bool get isMeshActive => _isMeshActive;
  String get myId => _myId;
  List<PeerModel> get peers => _peers.values.toList(growable: false);
  List<PeerModel> get connectedPeers =>
      _peers.values.where((p) => p.isConnected).toList(growable: false);

  /// Initializes the unified mesh engine for the current platform.
  Future<void> init({
    required String userId,
    required String name,
    required String dept,
  }) async {
    _myId = userId;
    _myName = name;
    _myDept = dept;

    // Required format: "Name|Dept|UserId" e.g. "Bili Mah|TEE|U21TT1234"
    final deviceName = '$name|$dept|$userId';

    if (Platform.isAndroid) {
      await _initAndroid(deviceName);
    } else if (Platform.isIOS) {
      await _initIOS(deviceName);
    }

    _isInitialized = true;
  }

  Future<void> _initAndroid(String deviceName) async {
    _nearbyService ??= NearbyService();

    await _nearbyService!.init(
      serviceType: serviceType,
      strategy: Strategy.P2P_CLUSTER,
      deviceName: deviceName,
      callback: (isRunning) async {
        if (isRunning && _isMeshActive) {
          await _nearbyService!.startAdvertisingPeer();
          await _nearbyService!.startBrowsingForPeers();
        }
      },
    );

    _androidStateSub?.cancel();
    _androidStateSub = _nearbyService!.stateChangedSubscription(
      callback: (List<Device> devicesList) {
        final updated = <String, PeerModel>{};
        for (final device in devicesList) {
          final mappedState = switch (device.state) {
            SessionState.connected => PeerConnectionState.connected,
            SessionState.connecting => PeerConnectionState.connecting,
            SessionState.notConnected => PeerConnectionState.discovered,
          };

          updated[device.deviceId] = PeerModel.fromDeviceName(
            peerId: device.deviceId,
            deviceName: device.deviceName,
            state: mappedState,
          );
        }

        _peers
          ..clear()
          ..addAll(updated);
        onPeersUpdated?.call(peers);
        _flushRelayBufferToConnectedPeers();
      },
    );

    _androidDataSub?.cancel();
    _androidDataSub = _nearbyService!.dataReceivedSubscription(
      callback: (dynamic data) {
        final senderPeerId = data['deviceId']?.toString() ?? '';
        final rawPayload = data['message']?.toString() ?? '';
        if (rawPayload.isNotEmpty) {
          _handleIncomingJsonString(rawPayload, fromPeerId: senderPeerId);
        }
      },
    );
  }

  Future<void> _initIOS(String peerName) async {
    _multipeer ??= MultipeerConnectivity();

    await _multipeer!.initialize(
      serviceType: serviceType,
      peerName: peerName,
    );

    // Auto-accept incoming invitations on iOS
    _iosInviteSub?.cancel();
    _iosInviteSub = _multipeer!.onInvitationReceived.listen((invitation) async {
      await _multipeer!.acceptInvitation(invitation.peerId);
    });

    _iosPeerSub?.cancel();
    _iosPeerSub = _multipeer!.onPeersChanged.listen((mcPeers) {
      final updated = <String, PeerModel>{};
      for (final peer in mcPeers) {
        final mappedState = peer.isConnected
            ? PeerConnectionState.connected
            : (peer.isConnecting
                ? PeerConnectionState.connecting
                : PeerConnectionState.discovered);

        updated[peer.peerId] = PeerModel.fromDeviceName(
          peerId: peer.peerId,
          deviceName: peer.displayName,
          state: mappedState,
        );
      }

      _peers
        ..clear()
        ..addAll(updated);
      onPeersUpdated?.call(peers);
      _flushRelayBufferToConnectedPeers();
    });

    _iosDataSub?.cancel();
    _iosDataSub = _multipeer!.onDataReceived.listen((packet) {
      final rawPayload = utf8.decode(packet.data, allowMalformed: true);
      if (rawPayload.isNotEmpty) {
        _handleIncomingJsonString(rawPayload, fromPeerId: packet.peerId);
      }
    });
  }

  /// Starts both advertising and browsing on the active platform engine.
  Future<void> startMesh() async {
    if (!_isInitialized) {
      throw StateError('MeshService.init() must be called before startMesh()');
    }

    _isMeshActive = true;
    onMeshStateChanged?.call(true);

    if (Platform.isAndroid && _nearbyService != null) {
      await _nearbyService!.startAdvertisingPeer();
      await _nearbyService!.startBrowsingForPeers();
    } else if (Platform.isIOS && _multipeer != null) {
      await _multipeer!.startAdvertising();
      await _multipeer!.startBrowsing();
    }
  }

  /// Stops advertising and browsing while keeping profile state intact.
  Future<void> stopMesh() async {
    _isMeshActive = false;
    onMeshStateChanged?.call(false);

    if (Platform.isAndroid && _nearbyService != null) {
      await _nearbyService!.stopAdvertisingPeer();
      await _nearbyService!.stopBrowsingForPeers();
    } else if (Platform.isIOS && _multipeer != null) {
      await _multipeer!.stopAdvertising();
      await _multipeer!.stopBrowsing();
    }
  }

  /// Invites a discovered peer to establish a direct P2P session.
  Future<void> invitePeer(String peerId) async {
    final existing = _peers[peerId];
    if (existing != null) {
      _peers[peerId] =
          existing.copyWith(state: PeerConnectionState.connecting);
      onPeersUpdated?.call(peers);
    }

    if (Platform.isAndroid && _nearbyService != null) {
      final deviceName =
          existing != null ? '${existing.name}|${existing.dept}|${existing.userId}' : peerId;
      await _nearbyService!.invitePeer(
        deviceID: peerId,
        deviceName: deviceName,
      );
    } else if (Platform.isIOS && _multipeer != null) {
      await _multipeer!.invitePeer(peerId);
    }
  }

  /// Sends a compressed AAC-LC voice note through the mesh.
  /// Returns the created [MessageModel] so the UI can render it immediately.
  Future<MessageModel> sendVoiceNote({
    required String targetId,
    required Uint8List voiceBytes,
    required String targetName,
    int durationSeconds = 0,
  }) async {
    final clampedDuration = durationSeconds.clamp(0, maxVoiceSeconds);
    final message = MessageModel(
      id: _uuid.v4(),
      senderId: _myId,
      senderName: _myName,
      senderDept: _myDept,
      type: MessageType.voice,
      voiceBytes: voiceBytes,
      timestamp: DateTime.now(),
      hopCount: 0,
      targetId: targetId,
      durationSeconds: clampedDuration,
    );

    _seenMessageIds.add(message.id);

    final envelope = <String, dynamic>{
      'meta': message.toJson(),
      'voiceBase64': base64Encode(voiceBytes),
      'targetName': targetName,
    };

    await _routeOutboundEnvelope(envelope, targetId: targetId);
    return message;
  }

  /// Sends a text message using the same Store-and-Forward mesh envelope.
  Future<MessageModel> sendTextMessage({
    required String targetId,
    required String text,
    required String targetName,
  }) async {
    final message = MessageModel(
      id: _uuid.v4(),
      senderId: _myId,
      senderName: _myName,
      senderDept: _myDept,
      type: MessageType.text,
      text: text,
      timestamp: DateTime.now(),
      hopCount: 0,
      targetId: targetId,
    );

    _seenMessageIds.add(message.id);

    final envelope = <String, dynamic>{
      'meta': message.toJson(),
      'voiceBase64': '',
      'targetName': targetName,
    };

    await _routeOutboundEnvelope(envelope, targetId: targetId);
    return message;
  }

  /// Routing step on send:
  /// - If target is directly connected, send direct.
  /// - Otherwise (or for group rooms), broadcast to ALL connected nodes.
  Future<void> _routeOutboundEnvelope(
    Map<String, dynamic> envelope, {
    required String targetId,
    String? excludePeerId,
  }) async {
    final encoded = jsonEncode(envelope);
    final directPeer = _peers.values.where(
      (p) => (p.id == targetId || p.userId == targetId) && p.isConnected,
    );

    if (directPeer.isNotEmpty) {
      await _dispatchRawToPeer(directPeer.first.id, encoded);
      return;
    }

    // Target not directly connected or is a group: broadcast to all connected nodes
    final recipients = connectedPeers.where((p) => p.id != excludePeerId);
    if (recipients.isEmpty) {
      // Delay-tolerant queue for when a node enters range
      _enqueueForRelay(envelope);
      return;
    }

    for (final peer in recipients) {
      await _dispatchRawToPeer(peer.id, encoded);
    }
  }

  Future<void> _dispatchRawToPeer(String peerId, String jsonPayload) async {
    if (Platform.isAndroid && _nearbyService != null) {
      await _nearbyService!.sendMessage(peerId, jsonPayload);
    } else if (Platform.isIOS && _multipeer != null) {
      final bytes = Uint8List.fromList(utf8.encode(jsonPayload));
      await _multipeer!.sendData(peerId: peerId, data: bytes);
    }
  }

  /// Routing step on receive:
  /// 1. Decode JSON envelope.
  /// 2. If `targetId == myId` (or group channel), deliver to chat and decode base64 voice.
  /// 3. Else if `hopCount < 5`, increment `hopCount` by 1 and forward to all connected nodes.
  void _handleIncomingJsonString(String rawJson, {required String fromPeerId}) {
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      final meta = decoded['meta'] as Map<String, dynamic>?;
      if (meta == null) return;

      final msgId = meta['id']?.toString() ?? '';
      if (msgId.isEmpty || _seenMessageIds.contains(msgId)) {
        return; // Prevent routing loops
      }
      _seenMessageIds.add(msgId);

      final targetId = meta['targetId']?.toString() ?? '';
      final hopCount = (meta['hopCount'] as num?)?.toInt() ?? 0;
      final isGroupMessage = targetId.startsWith('group:');
      final isForMe = targetId == _myId || isGroupMessage;

      if (isForMe) {
        final voiceBase64 = decoded['voiceBase64']?.toString() ?? '';
        final voiceBytes =
            voiceBase64.isNotEmpty ? base64Decode(voiceBase64) : null;

        final delivered = MessageModel.fromJson(
          meta,
          decodedVoiceBytes: voiceBytes,
        );
        onMessageReceived?.call(delivered);
      }

      // Store-and-Forward relay if not exclusively for me (or if group broadcast)
      if ((!isForMe || isGroupMessage) && hopCount < maxHops) {
        final forwardedMeta = Map<String, dynamic>.from(meta)
          ..['hopCount'] = hopCount + 1;

        final forwardedEnvelope = <String, dynamic>{
          'meta': forwardedMeta,
          'voiceBase64': decoded['voiceBase64'] ?? '',
          'targetName': decoded['targetName'] ?? '',
        };

        _enqueueForRelay(forwardedEnvelope);
        _routeOutboundEnvelope(
          forwardedEnvelope,
          targetId: targetId,
          excludePeerId: fromPeerId,
        );
      }
    } catch (_) {
      // Ignore malformed payloads from unknown nearby services
    }
  }

  void _enqueueForRelay(Map<String, dynamic> envelope) {
    if (_relayBuffer.length >= 40) {
      _relayBuffer.removeAt(0);
    }
    _relayBuffer.add(envelope);
  }

  Future<void> _flushRelayBufferToConnectedPeers() async {
    if (_relayBuffer.isEmpty || connectedPeers.isEmpty) return;
    final pending = List<Map<String, dynamic>>.from(_relayBuffer);
    _relayBuffer.clear();

    for (final envelope in pending) {
      final encoded = jsonEncode(envelope);
      for (final peer in connectedPeers) {
        await _dispatchRawToPeer(peer.id, encoded);
      }
    }
  }

  void dispose() {
    _androidStateSub?.cancel();
    _androidDataSub?.cancel();
    _iosPeerSub?.cancel();
    _iosDataSub?.cancel();
    _iosInviteSub?.cancel();
    if (Platform.isAndroid) {
      _nearbyService?.stopAllService();
    } else if (Platform.isIOS) {
      _multipeer?.stopAdvertising();
      _multipeer?.stopBrowsing();
    }
    _isMeshActive = false;
    _isInitialized = false;
  }
}
