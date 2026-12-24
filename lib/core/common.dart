class Validate {
  static final RegExp emailExp = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,253}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,253}[a-zA-Z0-9])?)*$",
  );

  static final RegExp hostAddressExp = RegExp(r"^http[s]{0,1}://.+$");

  static String? username(String? username) {
    if (username == null || username.isEmpty) {
      return "Invalid username";
    }
    return null;
  }

  static String? password(String? password, {String? invalidText}) {
    if (password == null || password.length < 6 || password.length > 128) {
      return invalidText ?? "Password must be between 6 and 128 characters";
    }
    return null;
  }

  static String? email(String? email) {
    if (email == null || email.isEmpty || !emailExp.hasMatch(email)) {
      return "Invalid email";
    }

    return null;
  }

  static String? path(String? path) {
    if (path == null || path.isEmpty) {
      return "Invalid path";
    }
    return null;
  }

  static String? serverAddress(String? address, {String? invalidText}) {
    final value = address?.trim() ?? '';
    final uri = value.isEmpty ? null : Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return invalidText ?? "Invalid address";
    }

    return null;
  }
}
