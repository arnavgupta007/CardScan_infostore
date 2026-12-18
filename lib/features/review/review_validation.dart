/// Validation rules shared by the review form and its unit tests.
class ReviewValidation {
  static final RegExp _email = RegExp(r"^[^\s@]+@[^\s@]+\.[^\s@]+$");

  static String? validateEmail(String value) {
    final email = value.trim();
    if (email.isEmpty) return null;
    return _email.hasMatch(email) ? null : 'Enter a valid email address.';
  }

  static String? validatePhone(String value) {
    final phone = value.trim();
    if (phone.isEmpty || phone.contains(RegExp(r'[xX]'))) return null;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 8 ? null : 'Enter at least 8 digits.';
  }

  static String? phoneWarning(String value) => value.contains(RegExp(r'[xX]'))
      ? 'Masked number—please verify it.'
      : null;

  static String? validateIdentity(String name, String company) {
    return name.trim().isNotEmpty || company.trim().isNotEmpty
        ? null
        : 'Enter a name or company.';
  }

  static bool isValid({
    required String name,
    required String company,
    required String phone,
    required String email,
  }) =>
      validateIdentity(name, company) == null &&
      validatePhone(phone) == null &&
      validateEmail(email) == null;
}
