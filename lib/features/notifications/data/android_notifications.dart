import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/due_reminder.dart';

class AndroidNotifications implements NotificationGateway {
  final _local = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<void>.broadcast();
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _pushOpened;
  Future<void>? _initialization;

  static const _pushIdBase = 0x40000000;
  static const _reminderChannel = AndroidNotificationChannel(
    'gigfire_due_reminders',
    'Task reminders',
    description: 'Reminders for unfinished tasks due today',
  );
  static const _pushChannel = AndroidNotificationChannel(
    'gigfire_updates',
    'GigFire updates',
    description: 'Messages sent to GigFire through Firebase',
    importance: Importance.high,
  );

  AndroidFlutterLocalNotificationsPlugin get _android => _local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  @override
  Stream<void> get opened => _opened.stream;

  Future<void> _ensureReady() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_gigfire'),
        ),
        onDidReceiveNotificationResponse: (_) => _openTasks(),
      );
      await _android.createNotificationChannel(_reminderChannel);
      await _android.createNotificationChannel(_pushChannel);
    } on Exception {
      _initialization = null;
      rethrow;
    }

    _foreground = FirebaseMessaging.onMessage.listen(
      (message) => unawaited(_showPush(message)),
    );
    _pushOpened = FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => _openTasks(),
    );
    unawaited(_openInitialNotification());
  }

  void _openTasks() {
    if (!_opened.isClosed) _opened.add(null);
  }

  Future<void> _openInitialNotification() async {
    try {
      final local = await _local.getNotificationAppLaunchDetails();
      final remote = await FirebaseMessaging.instance.getInitialMessage();
      if (local?.didNotificationLaunchApp == true || remote != null) {
        _openTasks();
      }
    } on Exception {
      debugPrint('Unable to read the initial GigFire notification.');
    }
  }

  Future<void> _showPush(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null || _opened.isClosed) return;
    try {
      if (!await isAllowed()) return;
      final key =
          message.messageId ??
          '${notification.title}|${notification.body}|${message.sentTime}';
      await _local.show(
        id: _pushIdBase | (key.hashCode & (_pushIdBase - 1)),
        title: notification.title,
        body: notification.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'gigfire_updates',
            'GigFire updates',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } on Exception {
      debugPrint('Unable to display a GigFire notification.');
    }
  }

  @override
  Future<bool> isAllowed() async {
    await _ensureReady();
    return await _android.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    if (await isAllowed()) return true;
    await _android.requestNotificationsPermission();
    return isAllowed();
  }

  @override
  Future<void> sendSignInWelcome(String uid) async {
    try {
      final auth = FirebaseAuth.instance;
      if (_opened.isClosed || auth.currentUser?.uid != uid) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null ||
          token.isEmpty ||
          _opened.isClosed ||
          auth.currentUser?.uid != uid) {
        return;
      }

      await FirebaseFunctions.instanceFor(
        region: 'asia-south1',
      ).httpsCallable('sendSignInWelcome').call({'uid': uid, 'token': token});
    } on FirebaseFunctionsException catch (error) {
      debugPrint(
        'Unable to send the GigFire sign-in notification (${error.code}).',
      );
    } on Exception {
      debugPrint('Unable to send the GigFire sign-in notification.');
    }
  }

  @override
  Future<void> reconcileReminders({
    required String? uid,
    required Map<int, DueReminder> reminders,
    required Set<int> knownDays,
    required bool authoritative,
  }) async {
    await _ensureReady();
    final now = DateTime.now();
    final current = {
      for (final item in await _local.pendingNotificationRequests())
        item.id: item.payload,
    };
    final today = reminderDayId(now);
    for (final item in current.entries) {
      final id = item.key;
      if (id >= _pushIdBase) continue;
      final belongsToAccount =
          uid != null && (item.value?.startsWith('$uid|') ?? false);
      if (!belongsToAccount ||
          id < today ||
          (!reminders.containsKey(id) &&
              (authoritative || knownDays.contains(id)))) {
        await _local.cancel(id: id);
      }
    }
    if (uid == null) return;

    for (final item in reminders.entries) {
      final (at: at, taskCount: count) = item.value;
      final payload = '$uid|${at.millisecondsSinceEpoch}|$count';
      if (current[item.key] == payload) continue;
      if (!at.isAfter(DateTime.now())) {
        if (current.containsKey(item.key)) await _local.cancel(id: item.key);
        continue;
      }
      await _local.zonedSchedule(
        id: item.key,
        title: count == 1 ? '1 task due today' : '$count tasks due today',
        body: 'Open GigFire to see what’s due.',
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'gigfire_due_reminders',
            'Task reminders',
            visibility: NotificationVisibility.private,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
  }

  @override
  Future<void> close() async {
    try {
      await _initialization;
    } on Exception {
      // Nothing to release if Android setup failed.
    }
    await _foreground?.cancel();
    await _pushOpened?.cancel();
    await _opened.close();
  }
}
