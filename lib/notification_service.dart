import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:latihan_pertemuan8/api/api_service.dart';
import 'package:latihan_pertemuan8/firebase_options.dart';
import 'package:latihan_pertemuan8/notification_detail_screen.dart';
import 'package:latihan_pertemuan8/screens/chat_room_screen.dart';

/// Kunci global Navigator.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// HANDLER BACKGROUND / TERMINATED
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  debugPrint('[FCM] Pesan BACKGROUND: ${message.messageId}');
  debugPrint('[FCM] Data: ${message.data}');
}

class NotificationService {
  NotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static final FlutterLocalNotificationsPlugin _localNotif =
      FlutterLocalNotificationsPlugin();

  /// Stream untuk pesan yang masuk saat aplikasi dibuka.
  static final StreamController<RemoteMessage> _foregroundController =
      StreamController<RemoteMessage>.broadcast();

  static Stream<RemoteMessage> get onForegroundMessage =>
      _foregroundController.stream;

  /// Mengambil FCM token perangkat.
  static Future<String?> getToken() async {
    try {
      // ignore: deprecated_member_use
      return await _messaging.getToken();
    } catch (e) {
      debugPrint('[FCM] Gagal mengambil token: $e');
      return null;
    }
  }

  /// Channel Android.
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'Notifikasi Penting',
    description: 'Channel untuk notifikasi dari Firebase Cloud Messaging',
    importance: Importance.max,
  );

  static Future<void> init() async {
    // 1. Meminta izin notifikasi.
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    debugPrint('[FCM] Status izin: ${settings.authorizationStatus}');

    // 2. Inisialisasi local notifications.
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');

    await _localNotif.initialize(
      settings: const InitializationSettings(android: androidInit),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null) {
          _openDetail(jsonDecode(response.payload!) as Map<String, dynamic>);
        }
      },
    );

    await _localNotif
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    // 3. Mengambil FCM token.
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      debugPrint('[FCM] TOKEN: $token');
    } catch (e) {
      debugPrint('[FCM] Gagal mengambil token: $e');
    }

    // Memperbarui token jika token berubah.
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((newToken) async {
      debugPrint('[FCM] TOKEN BARU: $newToken');

      if (FirebaseAuth.instance.currentUser != null) {
        try {
          await ApiService.registerDevice(newToken);
        } on ApiException catch (e) {
          debugPrint('[API] Gagal memperbarui token: $e');
        }
      }
    });

    // 4. Subscribe ke topic kelas.
    await _messaging.subscribeToTopic('kelas');

    // 5. Pesan masuk saat aplikasi sedang dibuka.
    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    // 6. Aplikasi dibuka melalui notifikasi background.
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('[FCM] Dibuka dari BACKGROUND');
      _openDetail(_messageToMap(message));
    });

    // 7. Aplikasi dibuka melalui notifikasi terminated.
    final initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      debugPrint('[FCM] Dibuka dari kondisi MATI (terminated)');

      _openDetail(_messageToMap(initialMessage));
    }

    // 8. Aplikasi dibuka melalui notifikasi lokal.
    final launchDetails = await _localNotif.getNotificationAppLaunchDetails();

    final payload = launchDetails?.notificationResponse?.payload;

    if ((launchDetails?.didNotificationLaunchApp ?? false) && payload != null) {
      _openDetail(jsonDecode(payload) as Map<String, dynamic>);
    }
  }

  /// Menampilkan notifikasi saat aplikasi FOREGROUND.
  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    debugPrint('[FCM] Pesan FOREGROUND: ${message.notification?.title}');

    // Memberitahu halaman lain bahwa ada pesan masuk.
    _foregroundController.add(message);

    final notification = message.notification;

    // Data-only message, misalnya chat_read, tidak perlu popup.
    if (notification == null) return;

    // Mengecek apakah pesan berasal dari fitur chat.
    final isChat = message.data['type'] == 'chat';

    // Jika ruang chat tersebut sedang dibuka,
    // tidak perlu menampilkan notifikasi popup.
    final chatId = int.tryParse('${message.data['chat_id']}');

    if (isChat && chatId != null && chatId == ChatRoomScreen.activeChatId) {
      return;
    }

    await _localNotif.show(
      // ID yang sama untuk chat yang sama agar notifikasi
      // chat tersebut saling menggantikan.
      id: isChat ? 100000 + (chatId ?? 0) : notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: jsonEncode(_messageToMap(message)),
    );
  }

  /// Menggabungkan title, body, dan data menjadi satu Map.
  static Map<String, dynamic> _messageToMap(RemoteMessage message) {
    return {
      'title': message.notification?.title ?? '-',
      'body': message.notification?.body ?? '-',
      ...message.data,
    };
  }

  /// Membuka halaman berdasarkan jenis notifikasi.
  static void _openDetail(Map<String, dynamic> data) {
    void push() {
      final Widget page;

      // Jika notifikasi berasal dari fitur chat.
      if (data['type'] == 'chat') {
        final chatId = int.tryParse('${data['chat_id']}');

        // Jika chat_id tidak valid, buka detail notifikasi.
        if (chatId == null) {
          page = NotificationDetailScreen(data: data);
        } else {
          // Jika ruang chat sudah terbuka, tidak perlu
          // membuka halaman yang sama lagi.
          if (ChatRoomScreen.activeChatId == chatId) {
            return;
          }

          page = ChatRoomScreen(
            chatId: chatId,
            title: '${data['chat_title'] ?? data['title'] ?? 'Chat'}',
            avatarSeed: int.tryParse('${data['sender_id']}') ?? chatId,
          );
        }
      } else {
        // Notifikasi biasa tetap membuka halaman detail.
        page = NotificationDetailScreen(data: data);
      }

      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
    }

    // Menunggu Navigator siap jika aplikasi baru dijalankan.
    if (navigatorKey.currentState != null) {
      push();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        push();
      });
    }
  }
}
