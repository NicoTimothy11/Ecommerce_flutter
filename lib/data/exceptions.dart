class ListingsUnavailableException implements Exception {}

class BannedException implements Exception {}

class NoAddressException implements Exception {}

/// Sign-in / sign-up failed; [message] is safe to show to the user.
class AuthFailedException implements Exception {
  AuthFailedException(this.message);
  final String message;
  @override
  String toString() => message;
}
