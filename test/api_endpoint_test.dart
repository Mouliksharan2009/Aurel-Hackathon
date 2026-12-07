import 'package:aurel/core/api_endpoint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes a public HTTPS backend URL', () {
    expect(
      ApiEndpoint.normalize(' https://api.aurel.example/ '),
      'https://api.aurel.example',
    );
  });

  test('accepts HTTPS and development HTTP appropriately', () {
    expect(ApiEndpoint.validate('https://api.aurel.example'), isNull);
    expect(ApiEndpoint.validate('http://127.0.0.1:8000'), isNull);
    expect(
      ApiEndpoint.validate('http://127.0.0.1:8000', requireHttps: true),
      isNotNull,
    );
  });

  test('rejects incomplete and unsafe URLs', () {
    expect(ApiEndpoint.validate(''), isNotNull);
    expect(ApiEndpoint.validate('api.aurel.example'), isNotNull);
    expect(ApiEndpoint.validate('ftp://api.aurel.example'), isNotNull);
    expect(ApiEndpoint.validate('https://user:pass@api.aurel.example'), isNotNull);
    expect(ApiEndpoint.validate('https://api.aurel.example/#fragment'), isNotNull);
  });
}
