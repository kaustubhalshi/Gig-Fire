import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/theme_preferences.dart';

typedef ThemeState = ({ThemePreference preference, bool saveFailed});

final class ThemePreferenceChanged {
  const ThemePreferenceChanged(this.preference);

  final ThemePreference preference;
}

class ThemeBloc extends Bloc<ThemePreferenceChanged, ThemeState> {
  ThemeBloc(this._preferences, {required ThemePreference initialPreference})
    : super((preference: initialPreference, saveFailed: false)) {
    on<ThemePreferenceChanged>(
      _onPreferenceChanged,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final ThemePreferences _preferences;

  Future<void> _onPreferenceChanged(
    ThemePreferenceChanged event,
    Emitter<ThemeState> emit,
  ) async {
    final previous = state.preference;
    if (event.preference == previous) return;

    emit((preference: event.preference, saveFailed: false));
    try {
      await _preferences.save(event.preference);
    } on Exception {
      emit((preference: previous, saveFailed: true));
    }
  }
}
