import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/onboarding_preferences.dart';

enum OnboardingStatus { ready, saving, saveFailed, complete }

final class OnboardingFinished {
  const OnboardingFinished();
}

class OnboardingBloc extends Bloc<OnboardingFinished, OnboardingStatus> {
  OnboardingBloc(this._preferences, {required bool initiallyComplete})
    : super(
        initiallyComplete ? OnboardingStatus.complete : OnboardingStatus.ready,
      ) {
    on<OnboardingFinished>(_onFinished);
  }

  final OnboardingPreferences _preferences;

  Future<void> _onFinished(
    OnboardingFinished event,
    Emitter<OnboardingStatus> emit,
  ) async {
    if (state == OnboardingStatus.saving ||
        state == OnboardingStatus.complete) {
      return;
    }

    emit(OnboardingStatus.saving);
    try {
      await _preferences.markComplete();
      emit(OnboardingStatus.complete);
    } on Exception {
      emit(OnboardingStatus.saveFailed);
    }
  }
}
