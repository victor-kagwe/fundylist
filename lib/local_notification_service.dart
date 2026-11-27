import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    const androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(settings);

    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.requestNotificationsPermission();
  }

  static Future<void> showBookingSuccess({
    required int bookingId,
    required String reference,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'fundylist_bookings',
      'Booking notifications',
      channelDescription: 'Updates about your FundyList bookings',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      bookingId,
      'Booking request submitted',
      reference.isEmpty
          ? 'Your booking request was submitted successfully.'
          : 'Your booking request $reference was submitted successfully.',
      details,
    );
  }

  static Future<void> showBookingUpdate({
    required int bookingId,
    required String message,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'fundylist_bookings',
      'Booking notifications',
      channelDescription: 'Updates about your FundyList bookings',
      importance: Importance.high,
      priority: Priority.high,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _notifications.show(
      bookingId,
      'FundyList booking update',
      message,
      details,
    );
  }
}