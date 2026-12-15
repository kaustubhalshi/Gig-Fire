import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Future<void> initializeFirebase() async {
  try {
    // The Android resources and the iOS Runner bundle supply the app options.
    await Firebase.initializeApp();
  } catch (error) {
    if (!kDebugMode || !_isMissingNativeConfiguration(error)) rethrow;
    debugPrint('GigFire is running without its Firebase app configuration.');
    return;
  }

  if (defaultTargetPlatform == TargetPlatform.iOS) {
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
  }
}

bool _isMissingNativeConfiguration(Object error) {
  return switch (error) {
    FirebaseException(:final plugin, :final code) =>
      plugin == 'core' && code == 'not-initialized',
    // Android reports missing resources through the native plugin channel.
    PlatformException(:final code, :final message) =>
      defaultTargetPlatform == TargetPlatform.android &&
          code == 'Exception' &&
          (message?.contains('Failed to load FirebaseOptions from resource.') ??
              false),
    _ => false,
  };
}
