import 'package:flutter/material.dart';
import '../models/message_model.dart';
import '../models/peer_model.dart';
import '../models/user_profile.dart';
import '../services/mesh_service.dart';
import 'chat_screen.dart';
import 'setup_screen.dart';

class HomeScreen extends StatefulWidget {
  final UserProfile profile;

  const HomeScreen({super.key, required this.profile});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const Color _futGreen = Color(0xFF006400);

  static const List<Map<String, String>> _campusGroups = [
    {
      'id': 'group:tee-311',
      'name': 'TEE 311 - Gidan Kwano',
      'subtitle': 'Telecommunication Engineering Lecture Hall',
    },
    {
      'id': 'group:male-hostel-a',
      'name': 'Male Hostel Block A',
      'subtitle': 'Gidan Kwano Student Hostel Mesh',
    },
    {
      'id': 'group:fut-general',
      'name': 'FUT Minna General',
      'subtitle': 'Campus-wide Delay-Tolerant Relay',
    },
  ];

  late final TabController _tabController;
  final MeshService _mesh = MeshService.instance;

  List<PeerModel> _peers = [];
  bool _isMeshActive = false;
  final Map<String, List<MessageModel>> _conversations = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initMeshEngine();
  }

  Future<void> _initMeshEngine() async {
    _mesh.onPeersUpdated = (updatedPeers) {
      if (!mounted) return;
      setState(() => _peers = updatedPeers);
    };

    _mesh.onMeshStateChanged = (active) {
      if (!mounted) return;
      setState(() => _isMeshActive = active);
    };

    _mesh.onMessageReceived = (message) {
      if (!mounted) return;
      final channelKey = message.targetId.startsWith('group:')
          ? message.targetId
          : message.senderId;

      setState(() {
        _conversations.putIfAbsent(channelKey, () => []).add(message);
      });
    };

    await _mesh.init(
      userId: widget.profile.matricNo,
      name: widget.profile.fullName,
      dept: widget.profile.department,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _toggleMesh() async {
    if (_isMeshActive) {
      await _mesh.stopMesh();
    } else {
      await _mesh.startMesh();
    }
  }

  void _openChat({
    required String targetId,
    required String targetName,
    String? subtitle,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          profile: widget.profile,
          targetId: targetId,
          targetName: targetName,
          subtitle: subtitle,
          initialMessages: _conversations[targetId] ?? const [],
          onMessageAdded: (msg) {
            setState(() {
              _conversations.putIfAbsent(targetId, () => []).add(msg);
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nearbyCount = _peers.length;
    final initial = widget.profile.fullName.isNotEmpty
        ? widget.profile.fullName[0].toUpperCase()
        : 'F';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F4),
      appBar: AppBar(
        backgroundColor: _futGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FUT Minna Voice',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
            Text(
              'Offline • No Data • No Airtime',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Edit Profile',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => SetupScreen(existingProfile: widget.profile),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Nearby'),
            Tab(text: 'Chats'),
            Tab(text: 'Groups'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Profile & Mesh Status Card
          Container(
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: _futGreen,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.profile.fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${widget.profile.department} • ${widget.profile.hostelCampus}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$nearbyCount Nearby • ${_isMeshActive ? 'Mesh Active' : 'Mesh Idle'}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _isMeshActive ? _futGreen : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _toggleMesh,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _isMeshActive ? Colors.red.shade700 : _futGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    _isMeshActive ? 'STOP MESH' : 'START MESH',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildNearbyTab(),
                _buildChatsTab(),
                _buildGroupsTab(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _toggleMesh,
        backgroundColor: _isMeshActive ? Colors.red.shade700 : _futGreen,
        foregroundColor: Colors.white,
        icon: Icon(
          _isMeshActive ? Icons.portable_wifi_off : Icons.wifi_tethering,
        ),
        label: Text(_isMeshActive ? 'Stop Mesh' : 'Start Mesh'),
      ),
    );
  }

  Widget _buildNearbyTab() {
    if (_peers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.radar_rounded,
                size: 56,
                color: _isMeshActive ? _futGreen : Colors.grey.shade400,
              ),
              const SizedBox(height: 12),
              Text(
                _isMeshActive
                    ? 'Scanning for nearby FUT Minna students...'
                    : 'Tap START MESH to discover students around you without data.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 88),
      itemCount: _peers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final peer = _peers[index];
        final letter =
            peer.name.isNotEmpty ? peer.name[0].toUpperCase() : 'S';

        final statusLabel = switch (peer.state) {
          PeerConnectionState.connected => 'Connected - Tap to Chat',
          PeerConnectionState.connecting => 'Connecting...',
          PeerConnectionState.discovered => 'Tap to Connect',
        };

        return ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          leading: CircleAvatar(
            backgroundColor:
                peer.isConnected ? _futGreen : Colors.grey.shade300,
            foregroundColor: peer.isConnected ? Colors.white : Colors.black87,
            child: Text(
              letter,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          title: Text(
            peer.name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text('${peer.dept} • $statusLabel'),
          trailing: Icon(
            peer.isConnected
                ? Icons.chat_bubble_outline
                : Icons.link_rounded,
            color: peer.isConnected ? _futGreen : Colors.grey.shade600,
          ),
          onTap: () {
            if (peer.isConnected) {
              _openChat(
                targetId: peer.userId,
                targetName: peer.name,
                subtitle: '${peer.dept} • Direct P2P',
              );
            } else {
              _mesh.invitePeer(peer.id);
            }
          },
        );
      },
    );
  }

  Widget _buildChatsTab() {
    final directEntries = _conversations.entries
        .where((e) => !e.key.startsWith('group:'))
        .toList();

    if (directEntries.isEmpty) {
      return Center(
        child: Text(
          'No direct voice chats yet.\nConnect to a nearby student to start.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 88),
      itemCount: directEntries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = directEntries[index];
        final messages = entry.value;
        final latest = messages.last;
        final preview = latest.type == MessageType.voice
            ? 'Voice Note (${((latest.voiceBytes?.length ?? 0) / 1024).toStringAsFixed(1)} KB)'
            : (latest.text ?? '');

        return ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          leading: CircleAvatar(
            backgroundColor: _futGreen,
            foregroundColor: Colors.white,
            child: Text(latest.senderName[0].toUpperCase()),
          ),
          title: Text(
            latest.senderName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => _openChat(
            targetId: entry.key,
            targetName: latest.senderName,
            subtitle: latest.senderDept,
          ),
        );
      },
    );
  }

  Widget _buildGroupsTab() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 88),
      itemCount: _campusGroups.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final group = _campusGroups[index];
        return ListTile(
          tileColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          leading: const CircleAvatar(
            backgroundColor: _futGreen,
            foregroundColor: Colors.white,
            child: Icon(Icons.groups_rounded),
          ),
          title: Text(
            group['name']!,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(group['subtitle']!),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openChat(
            targetId: group['id']!,
            targetName: group['name']!,
            subtitle: 'Mesh Broadcast Channel',
          ),
        );
      },
    );
  }
}
