import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:zibaexpress/core/app_config.dart';

String token(String role) =>
    'header.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.signature';
void main() {
  test('Hosted configuration accepts publishable and legacy anon keys', () {
    expect(
      AppConfig.validate(
        'https://project.supabase.co/',
        'sb_publishable_example',
      ).url,
      'https://project.supabase.co',
    );
    expect(
      AppConfig.validate(
        'https://project.supabase.co',
        token('anon'),
      ).publishableKey,
      token('anon'),
    );
  });
  test('Privileged and malformed keys are rejected', () {
    for (final key in [
      'sb_secret_example',
      token('service_role'),
      token('authenticated'),
      'invalid',
      '',
    ]) {
      expect(
        () => AppConfig.validate('https://project.supabase.co', key),
        throwsFormatException,
      );
    }
  });
  test('Hosted plaintext, credentials and query strings are rejected', () {
    for (final url in [
      'http://project.supabase.co',
      'https://user:pass@project.supabase.co',
      'https://project.supabase.co?key=example',
      'https://project.supabase.co/rest/v1',
      '',
    ]) {
      expect(
        () => AppConfig.validate(url, 'sb_publishable_example'),
        throwsFormatException,
      );
    }
  });
  test('Loopback development configuration is allowed', () {
    expect(
      AppConfig.validate(
        'http://127.0.0.1:54321',
        'sb_publishable_example',
      ).url,
      'http://127.0.0.1:54321',
    );
  });
}
