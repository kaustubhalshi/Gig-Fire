import 'package:shared_preferences/shared_preferences.dart';

import '../domain/due_reminder.dart';

class LocalReminderPreferences implements ReminderPreferences {
  const LocalReminderPreferences(this._preferences);

  final SharedPreferencesAsync _preferences;

  @override
  Future<int?> readMinute(String uid) async {
    final minute = await _preferences.getInt('reminderMinute:$uid');
    return minute != null && minute >= 0 && minute < 1440 ? minute : null;
  }

  @override
  Future<void> saveMinute(String uid, int? minute) => minute == null
      ? _preferences.remove('reminderMinute:$uid')
      : _preferences.setInt('reminderMinute:$uid', minute);
}
