import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'strings.dart';

/// A daily on-device reminder at 19:00.
class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
        settings: const InitializationSettings(
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false)));
    _ready = true;
  }

  /// Turns the reminder on; false when the user refused notifications.
  static Future<bool> enable() async {
    await _init();
    final allowed = await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
    if (allowed != true) return false;
    await schedule();
    return true;
  }

  static Future<void> schedule() async {
    await _init();
    final now = DateTime.now();
    var at = DateTime(now.year, now.month, now.day, 19);
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, 19);
    await _plugin.zonedSchedule(
      id: 1,
      title: t('reminder_title'),
      body: t('reminder_body'),
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(iOS: DarwinNotificationDetails()),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  static Future<void> disable() async {
    await _init();
    await _plugin.cancel(id: 1);
  }
}
