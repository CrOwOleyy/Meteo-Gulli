/// Types d'erreurs que Toboo sait expliquer aux enfants.
enum FailureKind {
  noNetwork,
  permissionDenied,
  permissionDeniedForever,
  locationDisabled,
  cityNotFound,
  needCity,
  server,
  unknown,
}

class AppFailure implements Exception {
  const AppFailure(this.kind, [this.detail]);

  final FailureKind kind;

  /// Détail technique (journal) ou mot recherché pour « ville introuvable ».
  final String? detail;

  bool get isLocationProblem => switch (kind) {
        FailureKind.permissionDenied ||
        FailureKind.permissionDeniedForever ||
        FailureKind.locationDisabled =>
          true,
        _ => false,
      };

  @override
  String toString() => 'AppFailure($kind${detail == null ? '' : ', $detail'})';
}
