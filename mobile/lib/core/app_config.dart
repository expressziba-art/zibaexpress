import 'dart:convert';

class AppConfig {
  final String url, publishableKey;
  const AppConfig._(this.url, this.publishableKey);
  factory AppConfig.fromEnvironment() => AppConfig.validate(
    const String.fromEnvironment('SUPABASE_URL'),
    const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );
  factory AppConfig.validate(String rawUrl, String rawKey) {
    final url = rawUrl.trim(),
        key = rawKey.trim(),
        uri = Uri.tryParse(rawUrl.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !['', '/'].contains(uri.path) ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host)))) {
      throw const FormatException(
        'Provide a valid HTTPS Supabase Project URL.',
      );
    }
    if (key.startsWith('sb_secret_')) {
      throw const FormatException(
        'A secret key cannot be used in the customer app. Use a publishable key.',
      );
    }
    if (!key.startsWith('sb_publishable_')) {
      try {
        final parts = key.split('.');
        if (parts.length != 3) throw const FormatException();
        final payload =
            jsonDecode(
                  utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
                )
                as Map<String, dynamic>;
        if (payload['role'] != 'anon') throw const FormatException();
      } catch (_) {
        throw const FormatException(
          'Use a publishable key or legacy anon key, never a service-role key.',
        );
      }
    }
    return AppConfig._(url.replaceFirst(RegExp(r'/+$'), ''), key);
  }
}
