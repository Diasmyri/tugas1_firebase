// [Materi 10] Unit test model & format waktu chat.
// Jalankan: flutter test test/chat_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latihan_pertemuan8/models/activity.dart';
import 'package:latihan_pertemuan8/models/app_notification.dart';
import 'package:latihan_pertemuan8/models/chat.dart';
import 'package:latihan_pertemuan8/utils/chat_format.dart';
import 'package:latihan_pertemuan8/widgets/chat_widgets.dart';

void main() {
  group('ChatMessage', () {
    final json = {
      'id': 12,
      'conversation_id': 3,
      'sender_id': 6,
      'sender_name': 'Ani',
      'body': 'Halo 👋',
      'client_id': 'abc-1',
      'created_at': '2026-12-21T14:05:00',
      'is_mine': true,
    };

    test('fromJson membaca semua field', () {
      final m = ChatMessage.fromJson(json);
      expect(m.id, 12);
      expect(m.body, 'Halo 👋');
      expect(m.isMine, isTrue);
      expect(m.createdAt, DateTime(2026, 12, 21, 14, 5));
    });

    test('status centang dihitung dari progres lawan', () {
      final m = ChatMessage.fromJson(json);
      expect(m.statusWith(deliveredUpTo: 0, readUpTo: 0), MessageStatus.sent);
      expect(
        m.statusWith(deliveredUpTo: 12, readUpTo: 0),
        MessageStatus.delivered,
      );
      expect(m.statusWith(deliveredUpTo: 20, readUpTo: 15), MessageStatus.read);
    });

    test('pesan pending & gagal', () {
      final p = ChatMessage.pending(
        conversationId: 3,
        body: 'x',
        clientId: 'c1',
      );
      expect(p.id, isNull);
      expect(
        p.statusWith(deliveredUpTo: 99, readUpTo: 99),
        MessageStatus.sending,
      );
      final failed = p.copyWith(localStatus: MessageStatus.failed);
      expect(
        failed.statusWith(deliveredUpTo: 0, readUpTo: 0),
        MessageStatus.failed,
      );
      expect(failed.clientId, 'c1');
    });
  });

  test('Conversation.fromJson + status pesan terakhir', () {
    final c = Conversation.fromJson({
      'id': 3,
      'type': 'private',
      'title': 'Sari Dewi',
      'peer': {
        'id': 2,
        'name': 'Sari Dewi',
        'email': 'sari@kampus.ac.id',
        'role': 'mahasiswa',
      },
      'last_message': {
        'id': 40,
        'conversation_id': 3,
        'sender_id': 1,
        'body': 'Oke',
        'client_id': null,
        'created_at': '2026-12-21T09:00:00',
        'is_mine': true,
      },
      'unread_count': 2,
      'delivered_up_to': 40,
      'read_up_to': 39,
    });
    expect(c.peer!.displayName, 'Sari Dewi');
    expect(c.unreadCount, 2);
    expect(c.lastMessageStatus, MessageStatus.delivered);
  });

  group('format waktu', () {
    final now = DateTime(2026, 12, 21, 15, 0);

    test('daftar chat', () {
      expect(
        formatWaktuDaftar(DateTime(2026, 12, 21, 9, 5), now: now),
        '09:05',
      );
      expect(
        formatWaktuDaftar(DateTime(2026, 12, 20, 23, 0), now: now),
        'Kemarin',
      );
      expect(
        formatWaktuDaftar(DateTime(2026, 12, 1, 8, 0), now: now),
        '01/12/26',
      );
    });

    test('label tanggal', () {
      expect(formatLabelTanggal(DateTime(2026, 12, 21), now: now), 'Hari ini');
      expect(formatLabelTanggal(DateTime(2026, 12, 20), now: now), 'Kemarin');
      expect(
        formatLabelTanggal(DateTime(2026, 8, 17), now: now),
        '17 Agustus 2026',
      );
    });
  });

  group('status online', () {
    final now = DateTime(2026, 12, 21, 15, 0);

    test('ChatUser.fromJson membaca phone, last_seen_at, is_online', () {
      final u = ChatUser.fromJson({
        'id': 2,
        'name': 'Sari',
        'email': 's@k.id',
        'role': 'mahasiswa',
        'phone': '0812',
        'last_seen_at': '2026-12-21T14:05:00',
        'is_online': true,
      });
      expect(u.phone, '0812');
      expect(u.isOnline, isTrue);
      expect(u.lastSeenAt, DateTime(2026, 12, 21, 14, 5));
    });

    test('teks status di AppBar', () {
      expect(formatStatusOnline(isOnline: true, now: now), 'Online');
      expect(formatStatusOnline(isOnline: false, now: now), isNull);
      expect(
        formatStatusOnline(
          isOnline: false,
          lastSeenAt: DateTime(2026, 12, 21, 14, 5),
          now: now,
        ),
        'terakhir dilihat hari ini 14:05',
      );
      expect(
        formatStatusOnline(
          isOnline: false,
          lastSeenAt: DateTime(2026, 12, 20, 9, 10),
          now: now,
        ),
        'terakhir dilihat kemarin 09:10',
      );
      expect(
        formatStatusOnline(
          isOnline: false,
          lastSeenAt: DateTime(2026, 11, 2, 8, 0),
          now: now,
        ),
        'terakhir dilihat 02/11/26',
      );
    });
  });

  Conversation chat(
    int id,
    String title,
    String body,
    DateTime t, {
    int unread = 0,
    bool mine = false,
  }) => Conversation(
    id: id,
    type: 'private',
    title: title,
    unreadCount: unread,
    lastMessage: ChatMessage(
      id: id * 10,
      conversationId: id,
      senderId: 1,
      body: body,
      createdAt: t,
      isMine: mine,
    ),
  );

  test(
    'pencarian daftar chat (nama atau isi pesan, tanpa beda huruf besar/kecil)',
    () {
      final c = chat(1, 'Sari Dewi', 'Oke, siap!', DateTime(2026, 12, 21));
      expect(c.matches(''), isTrue);
      expect(c.matches('sari'), isTrue);
      expect(c.matches('SIAP'), isTrue);
      expect(c.matches('hendra'), isFalse);
    },
  );

  test('Aktivitas Terbaru: gabung chat + notifikasi, terbaru dulu, maks 3', () {
    AppNotification notif(int id, DateTime t, {bool read = false}) =>
        AppNotification.fromJson({
          'id': id,
          'title': 'Notif $id',
          'body': 'Isi',
          'image_url': null,
          'data': {},
          'target_type': 'user',
          'created_at': t.toIso8601String(),
          'is_read': read,
          'read_at': null,
        });
    final list = RecentActivity.merge(
      chats: [
        chat(1, 'Sari', 'Oke', DateTime(2026, 12, 21, 14, 5), mine: true),
        chat(2, 'Hendra', 'Pak, izin', DateTime(2026, 12, 20, 9, 0), unread: 3),
      ],
      notifications: [
        notif(7, DateTime(2026, 12, 21, 10, 0)),
        notif(8, DateTime(2026, 12, 19), read: true),
      ],
    );
    expect(list.map((a) => a.title), ['Sari', 'Notif 7', 'Hendra']);
    expect(list.first.subtitle, 'Anda: Oke');
    expect(list.first.kind, ActivityKind.chat);
    expect(list[2].unread, isTrue);
  });

  testWidgets('MessageBubble: pesan pendek & panjang tanpa overflow', (
    tester,
  ) async {
    ChatMessage m(String body, bool mine) => ChatMessage(
      id: 1,
      conversationId: 1,
      senderId: 1,
      body: body,
      createdAt: DateTime(2026, 12, 21, 14, 3),
      isMine: mine,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              MessageBubble(message: m('Halo Ani', false)),
              MessageBubble(
                message: m('Oke, siap!', true),
                status: MessageStatus.read,
              ),
              MessageBubble(
                message: m('Pesan panjang ' * 30, true),
                status: MessageStatus.sent,
                showTail: false,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('14:03'), findsNWidgets(3));
    expect(find.byIcon(Icons.done_all), findsOneWidget);
    expect(tester.takeException(), isNull); // tidak ada error layout
  });
}
