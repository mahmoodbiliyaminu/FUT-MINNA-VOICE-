enum PeerConnectionState { discovered, connecting, connected }

class PeerModel {
  final String id;
  final String name;
  final String dept;
  final String userId;
  final PeerConnectionState state;
  final DateTime lastSeen;

  const PeerModel({
    required this.id,
    required this.name,
    required this.dept,
    required this.userId,
    required this.state,
    required this.lastSeen,
  });

  bool get isConnected => state == PeerConnectionState.connected;

  PeerModel copyWith({
    String? id,
    String? name,
    String? dept,
    String? userId,
    PeerConnectionState? state,
    DateTime? lastSeen,
  }) {
    return PeerModel(
      id: id ?? this.id,
      name: name ?? this.name,
      dept: dept ?? this.dept,
      userId: userId ?? this.userId,
      state: state ?? this.state,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  /// Parses "Name|Dept|UserId" e.g. "Bili Mah|TEE|U21TT1234"
  factory PeerModel.fromDeviceName({
    required String peerId,
    required String deviceName,
    required PeerConnectionState state,
  }) {
    final parts = deviceName.split('|');
    final parsedName = parts.isNotEmpty && parts[0].trim().isNotEmpty
        ? parts[0].trim()
        : deviceName;
    final parsedDept =
        parts.length > 1 && parts[1].trim().isNotEmpty ? parts[1].trim() : 'FUT';
    final parsedUserId =
        parts.length > 2 && parts[2].trim().isNotEmpty ? parts[2].trim() : peerId;

    return PeerModel(
      id: peerId,
      name: parsedName,
      dept: parsedDept,
      userId: parsedUserId,
      state: state,
      lastSeen: DateTime.now(),
    );
  }
}
