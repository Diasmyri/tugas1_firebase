import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:latihan_pertemuan8/notification_service.dart';
import 'firebase_options.dart';
import 'widgets/auth_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Registrasi background handler FCM
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  // Jalankan aplikasi terlebih dahulu
  runApp(const MyApp());

  // Inisialisasi notifikasi setelah tampilan pertama muncul
  WidgetsBinding.instance.addPostFrameCallback((_) {
    initializeNotifications();
  });
}

// Inisialisasi notifikasi dengan penanganan error
Future<void> initializeNotifications() async {
  try {
    await NotificationService.init();
    debugPrint('[APP] NotificationService berhasil diinisialisasi');
  } catch (e) {
    debugPrint('[APP] Gagal inisialisasi notifikasi: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Firebase Auth Simple',
      navigatorKey: navigatorKey,
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const AuthWrapper(),
      debugShowCheckedModeBanner: false,
    );
  }
}
