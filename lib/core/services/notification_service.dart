import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService.instance;
});

/// Service terpusat untuk Push Notification (FCM) dan Local Notifications di Qantri
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _messaging;

  bool _isInitialized = false;
  String? _cachedFcmToken;

  // Set untuk mencegah spam notifikasi ganda pada tiket yang sama
  final Set<String> _notifiedEarlyWarning = {};
  final Set<String> _notifiedCalling = {};

  static const String _channelId = 'qantri_queue_channel';
  static const String _channelName = 'Notifikasi Antrean Qantri';
  static const String _channelDescription = 'Pemberitahuan perubahan status dan giliran antrean Qantri';

  /// Inisialisasi Firebase Messaging dan Local Notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Inisialisasi Flutter Local Notifications
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint('[NotificationService] Notifikasi ditekan: ${response.payload}');
        },
      );

      // Buat notification channel Android dengan tingkat kepentingan tinggi (Heads-up notification)
      final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDescription,
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
      }

      // 2. Inisialisasi Firebase Messaging dengan fallback aman (jika Firebase belum dikonfigurasi)
      await _initFirebaseMessaging();

      _isInitialized = true;
      debugPrint('[NotificationService] Inisialisasi notifikasi berhasil.');
    } catch (e) {
      debugPrint('[NotificationService] Peringatan saat inisialisasi notifikasi: $e');
      _isInitialized = true; // Tandai agar tidak hang
    }
  }

  Future<void> _initFirebaseMessaging() async {
    try {
      // Cek apakah Firebase sudah terinisialisasi
      if (Firebase.apps.isNotEmpty) {
        _messaging = FirebaseMessaging.instance;
        
        // Minta izin notifikasi
        final settings = await _messaging!.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );

        debugPrint('[NotificationService] Izin notifikasi FCM: ${settings.authorizationStatus}');

        if (settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional) {
          // ignore: deprecated_member_use
          _cachedFcmToken = await _messaging!.getToken();
          debugPrint('[NotificationService] FCM Token: $_cachedFcmToken');
        }

        // Listener pesan foreground
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          debugPrint('[NotificationService] Pesan FCM diterima saat foreground: ${message.notification?.title}');
          final notification = message.notification;
          if (notification != null) {
            showNotification(
              title: notification.title ?? 'Qantri Antrean',
              body: notification.body ?? '',
              payload: message.data['queue_id'],
            );
          }
        });
      } else {
        debugPrint('[NotificationService] Firebase app belum terpasang. Menggunakan mode simulasi token.');
      }
    } catch (e) {
      debugPrint('[NotificationService] FCM tidak aktif di platform/konfigurasi ini: $e');
    }
  }

  /// Dapatkan token perangkat untuk disimpan ke Supabase queues.fcm_token
  Future<String?> getDeviceToken() async {
    if (_cachedFcmToken != null) return _cachedFcmToken;

    try {
      if (_messaging != null) {
        // ignore: deprecated_member_use
        _cachedFcmToken = await _messaging!.getToken();
        return _cachedFcmToken;
      }
    } catch (e) {
      debugPrint('[NotificationService] Gagal mengambil FCM token: $e');
    }

    // Fallback token identitas unik per sesi jika Firebase tidak tersedia
    _cachedFcmToken = 'fcm_mock_${DateTime.now().millisecondsSinceEpoch}';
    return _cachedFcmToken;
  }

  /// Tampilkan notifikasi pop-up lokal (Heads-up alert)
  Future<void> showNotification({
    required String title,
    required String body,
    int id = 0,
    String? payload,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        ticker: 'Qantri Alert',
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint('[NotificationService] Error menampilkan notifikasi lokal: $e');
    }
  }

  /// Logika Trigger: Peringatan Dini (H-2) saat sisa antrean tinggal 2 orang
  Future<void> triggerEarlyWarningNotification({
    required String queueId,
    required String queueNumber,
    required int remainingPeople,
  }) async {
    if (_notifiedEarlyWarning.contains(queueId)) return;
    if (remainingPeople != 2) return;

    _notifiedEarlyWarning.add(queueId);

    await showNotification(
      id: queueId.hashCode ^ 1,
      title: 'Antrean Anda Sebentar Lagi Tiba! (H-2)',
      body: 'Sisa 2 orang lagi di depan nomor antrean $queueNumber Anda. Harap segera bersiap menuju lokasi.',
      payload: queueId,
    );
  }

  /// Logika Trigger: Giliran Tiba (Calling) saat status berubah menjadi 'calling'
  Future<void> triggerCallingNotification({
    required String queueId,
    required String queueNumber,
    String? serviceName,
  }) async {
    if (_notifiedCalling.contains(queueId)) return;

    _notifiedCalling.add(queueId);

    final serviceText = serviceName != null ? ' ($serviceName)' : '';

    await showNotification(
      id: queueId.hashCode ^ 2,
      title: 'Giliran Anda Telah Tiba! 🔔',
      body: 'Nomor Antrean $queueNumber$serviceText sedang dipanggil! Silakan segera tunjukkan QR Code ke kasir.',
      payload: queueId,
    );
  }

  /// Reset status notifikasi jika tiket selesai atau dibatalkan
  void clearQueueNotificationState(String queueId) {
    _notifiedEarlyWarning.remove(queueId);
    _notifiedCalling.remove(queueId);
  }
}
