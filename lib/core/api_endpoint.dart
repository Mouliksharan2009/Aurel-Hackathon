class ApiEndpoint {
  const ApiEndpoint._();

  static String normalize(String value) =>
      value.trim().replaceAll(RegExp(r'/+$'), '');

  static String? validate(String value, {bool requireHttps = false}) {
    final normalized = normalize(value);
    if (normalized.isEmpty) {
      return 'Enter the AUREL backend URL.';
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Enter a full URL, for example https://api.yourdomain.com.';
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return 'Only http:// and https:// backend URLs are supported.';
    }
    if (requireHttps && uri.scheme != 'https') {
      return 'Production builds require an HTTPS backend URL.';
    }
    if (uri.userInfo.isNotEmpty) {
      return 'Do not place credentials in the backend URL.';
    }
    if (uri.hasFragment) {
      return 'Remove the # fragment from the backend URL.';
    }
    return null;
  }
}
