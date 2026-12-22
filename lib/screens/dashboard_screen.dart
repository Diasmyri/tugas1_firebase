import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:latihan_pertemuan8/api/api_service.dart';
import 'package:latihan_pertemuan8/fcm_token_card.dart';
import 'package:latihan_pertemuan8/models/activity.dart';
import 'package:latihan_pertemuan8/models/app_notification.dart';
import 'package:latihan_pertemuan8/models/chat.dart';
import 'package:latihan_pertemuan8/models/user_profile.dart';
import 'package:latihan_pertemuan8/notification_detail_screen.dart';
import 'package:latihan_pertemuan8/notification_service.dart';
import 'package:latihan_pertemuan8/screens/chat_list_screen.dart';
import 'package:latihan_pertemuan8/screens/chat_room_screen.dart';
import 'package:latihan_pertemuan8/screens/contacts_screen.dart';
import 'package:latihan_pertemuan8/screens/inbox_screen.dart';
import 'package:latihan_pertemuan8/screens/profile_screen.dart';
import 'package:latihan_pertemuan8/widgets/chat_widgets.dart';
import 'package:latihan_pertemuan8/widgets/dashboard_widgets.dart';

/// Dashboard setelah login.
class DashboardScreen extends StatefulWidget {
  final User user;

  const DashboardScreen({super.key, required this.user});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<UserProfile> _profileFuture;

  NotificationPage? _notifs;
  ChatList? _chats;

  StreamSubscription? _messageSub;
  Timer? _refreshTimer;

  int get _unread => _notifs?.unreadCount ?? 0;

  int get _chatUnread => _chats?.totalUnread ?? 0;

  @override
  void initState() {
    super.initState();

    _profileFuture = _syncWithBackend();

    // Memperbarui data saat notifikasi masuk.
    _messageSub = NotificationService.onForegroundMessage.listen((_) {
      _loadUnread();
    });

    // Memperbarui ringkasan setiap 30 detik.
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _loadUnread(),
    );
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _refreshTimer?.cancel();

    super.dispose();
  }

  /// Login ke backend dan mendaftarkan FCM token.
  Future<UserProfile> _syncWithBackend() async {
    final profile = await ApiService.login();

    try {
      final token = await NotificationService.getToken();

      if (token != null) {
        await ApiService.registerDevice(token);
      }
    } on ApiException catch (e) {
      debugPrint('[API] Gagal mendaftarkan device: $e');
    }

    _loadUnread();

    return profile;
  }

  /// Mengambil notifikasi dan daftar chat.
  Future<void> _loadUnread() async {
    try {
      final page = await ApiService.getNotifications();

      if (mounted) {
        setState(() {
          _notifs = page;
        });
      }
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat notifikasi: $e');
    }

    try {
      final chats = await ApiService.getChats();

      if (mounted) {
        setState(() {
          _chats = chats;
        });
      }
    } on ApiException catch (e) {
      debugPrint('[API] Gagal memuat jumlah chat belum dibaca: $e');
    }
  }

  void _retry() {
    setState(() {
      _profileFuture = _syncWithBackend();
    });
  }

  /// Logout dan menghapus token perangkat dari backend.
  Future<void> _logout() async {
    try {
      final token = await NotificationService.getToken();

      if (token != null) {
        await ApiService.unregisterDevice(token);
      }
    } on ApiException catch (e) {
      debugPrint('[API] Gagal menghapus device: $e');
    }

    await FirebaseAuth.instance.signOut();
  }

  /// Membuka halaman dan memperbarui ringkasan setelah kembali.
  Future<void> _go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    _loadUnread();
  }

  Future<void> _openProfile(UserProfile profile) async {
    final updated = await Navigator.push<UserProfile>(
      context,
      MaterialPageRoute(builder: (_) => ProfileScreen(profile: profile)),
    );

    if (updated != null && mounted) {
      setState(() {
        _profileFuture = Future.value(updated);
      });
    }
  }

  Future<void> _openInbox() {
    return _go(const InboxScreen());
  }

  /// Membuka daftar chat.
  Future<void> _openChats() {
    return _go(const ChatListScreen());
  }

  /// Membuka aktivitas berdasarkan jenisnya.
  Future<void> _openActivity(RecentActivity activity) {
    if (activity.kind == ActivityKind.chat) {
      final chat = activity.chat!;

      return _go(
        ChatRoomScreen(
          chatId: chat.id,
          title: chat.title,
          avatarSeed: chat.peer?.id ?? chat.id,
        ),
      );
    }

    return _go(
      NotificationDetailScreen(data: activity.notification!.toDetailMap()),
    );
  }

  /// Menandai seluruh notifikasi sebagai sudah dibaca.
  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllAsRead();

      await _loadUnread();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua notifikasi ditandai sudah dibaca')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  /// Menampilkan informasi akun, FCM token, dan logout.
  void _showInfo(UserProfile? profile) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(profile?.displayName ?? widget.user.email ?? '-'),
                subtitle: Text(
                  '${widget.user.email ?? ''} • ${profile?.role ?? '-'}',
                ),
              ),
              const ExpansionTile(
                leading: Icon(Icons.vpn_key_outlined),
                title: Text('Info teknis: FCM Token'),
                children: [FcmTokenCard()],
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserProfile>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Dashboard'),
            actions: [
              // Tombol chat dan badge pesan belum dibaca.
              IconButton(
                tooltip: 'Chat',
                onPressed: _openChats,
                icon: Badge(
                  isLabelVisible: _chatUnread > 0,
                  backgroundColor: ChatColors.accent,
                  label: Text('$_chatUnread'),
                  child: const Icon(Icons.chat),
                ),
              ),
              IconButton(
                tooltip: 'Info & Logout',
                onPressed: () => _showInfo(profile),
                icon: const Icon(Icons.info_outline),
              ),
            ],
          ),
          body: _buildBody(snapshot),
        );
      },
    );
  }

  Widget _buildBody(AsyncSnapshot<UserProfile> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
              const SizedBox(height: 12),
              Text(snapshot.error.toString(), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _retry, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }

    final profile = snapshot.data!;

    final activities = RecentActivity.merge(
      chats: _chats?.items ?? const [],
      notifications: _notifs?.items ?? const [],
    );

    return RefreshIndicator(
      onRefresh: _loadUnread,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _header(profile),

          const SizedBox(height: 16),

          // Kartu Chat.
          DashboardCard(
            onTap: _openChats,
            child: Row(
              children: [
                const IconBubble(icon: Icons.chat),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Chat',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _chatUnread > 0
                            ? '$_chatUnread pesan belum dibaca'
                            : 'Kirim pesan ke teman & dosen',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.black45),
              ],
            ),
          ),

          const SectionTitle('Statistik'),

          Row(
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.bar_chart,
                  value: '$_chatUnread',
                  label: 'Pesan belum dibaca',
                  caption: '${_chats?.items.length ?? 0} percakapan',
                  onTap: _openChats,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  icon: Icons.insights,
                  color: Colors.orange.shade800,
                  value: '$_unread',
                  label: 'Notifikasi baru',
                  caption: '${_notifs?.items.length ?? 0} notifikasi terakhir',
                  onTap: _openInbox,
                ),
              ),
            ],
          ),

          const SectionTitle('Aktivitas Terbaru'),

          DashboardCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: activities.isEmpty
                ? const ListTile(
                    leading: Icon(Icons.schedule),
                    title: Text('Belum ada aktivitas'),
                    subtitle: Text(
                      'Pesan & notifikasi terbaru akan muncul di sini',
                    ),
                  )
                : Column(
                    children: [
                      for (final activity in activities)
                        ActivityTile(
                          activity: activity,
                          onTap: () => _openActivity(activity),
                        ),
                    ],
                  ),
          ),

          const SectionTitle('Aksi Cepat'),

          Row(
            children: [
              Expanded(
                child: QuickAction(
                  icon: Icons.edit_note,
                  label: 'Ubah\nProfil',
                  onTap: () => _openProfile(profile),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(
                  icon: Icons.inbox_outlined,
                  label: 'Kotak\nMasuk',
                  onTap: _openInbox,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(
                  icon: Icons.add_comment_outlined,
                  label: 'Chat\nBaru',
                  onTap: () => _go(const ContactsScreen()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickAction(
                  icon: Icons.done_all,
                  label: 'Tandai\nDibaca',
                  onTap: _markAllRead,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Bagian sapaan pengguna.
  Widget _header(UserProfile profile) {
    final photo = profile.photoUrl ?? widget.user.photoURL;

    final firstName = profile.displayName.split(' ').first;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openProfile(profile),
      child: Row(
        children: [
          photo != null
              ? CircleAvatar(radius: 30, backgroundImage: NetworkImage(photo))
              : ChatAvatar(
                  name: profile.displayName,
                  seed: profile.id,
                  radius: 30,
                ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halo, $firstName',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile.isComplete
                      ? '${profile.nim} • ${profile.prodi}'
                      : 'Lengkapi profil Anda (NIM & prodi) →',
                  style: TextStyle(
                    color: profile.isComplete
                        ? Colors.black54
                        : Colors.orange.shade800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
