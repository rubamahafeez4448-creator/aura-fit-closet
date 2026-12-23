class InputValidators {
  static final RegExp _namePattern = RegExp(r'^[A-Za-z]+(?: +[A-Za-z]+)*$');
  static final RegExp _emailPattern = RegExp(
    r"^[A-Z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[A-Z0-9!#$%&'*+/=?^_`{|}~-]+)*@(?:[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?\.)+[A-Z]{2,}$",
    caseSensitive: false,
  );
  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Please enter your full name.';
    if (name.replaceAll(' ', '').length < 2) {
      return 'Name must contain at least two letters.';
    }
    if (!_namePattern.hasMatch(name)) {
      return 'Use alphabetic characters and spaces only.';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Please enter your email.';
    if (email.length > 254 || !_emailPattern.hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Please enter a password.';
    if (password.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }
}
