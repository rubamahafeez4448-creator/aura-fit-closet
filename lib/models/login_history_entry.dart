class LoginHistoryEntry {
  final String id;
  final String userId;
  final DateTime loggedInAt;

  const LoginHistoryEntry({
    required this.id,
    required this.userId,
    required this.loggedInAt,
  });
}
