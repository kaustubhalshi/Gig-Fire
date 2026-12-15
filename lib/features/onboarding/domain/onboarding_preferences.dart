abstract interface class OnboardingPreferences {
  Future<bool> isComplete();

  Future<void> markComplete();
}
