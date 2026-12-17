/// What the dev flavour's mock API remembers about the account while the app
/// runs: a mock purchase turns Pro on, so `/me` answers `isPro: true`
/// (Sprint 5 spec S5-2). Dev only, and forgotten when the app stops.
final class MockAccountState {
  bool isPro = false;

  /// A `/me` answer with what this run changed.
  Object? apply(Object? body) => switch (body) {
    final Map<String, Object?> account when isPro => <String, Object?>{
      ...account,
      'isPro': true,
    },
    _ => body,
  };
}
