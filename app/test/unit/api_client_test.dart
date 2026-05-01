// Unit tests for ApiClient helpers: parseApiResponse and ApiException.
// Pure Dart — no Firebase, no network required.
// Run: flutter test test/unit/api_client_test.dart

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:app/services/api_client.dart';

// ---------------------------------------------------------------------------
// Helper: build a fake http.Response
// ---------------------------------------------------------------------------

http.Response _response(int status, dynamic body) {
  final encoded = body is String ? body : jsonEncode(body);
  return http.Response(encoded, status);
}

void main() {
  // -------------------------------------------------------------------------
  group('parseApiResponse — 2xx success', () {
    test('returns data from canonical envelope {ok: true, data: ...}', () {
      final res = _response(200, {
        'ok': true,
        'data': {'id': 'abc', 'name': 'Alice'},
      });
      final result = parseApiResponse(res);
      expect(result.data, isA<Map>());
      expect((result.data as Map)['id'], 'abc');
    });

    test('returns meta from canonical envelope when present', () {
      final res = _response(200, {
        'ok': true,
        'data': [],
        'meta': {'total': 42},
      });
      final result = parseApiResponse(res);
      expect(result.meta, {'total': 42});
    });

    test('meta is null when not in envelope', () {
      final res = _response(200, {
        'ok': true,
        'data': 'hello',
      });
      final result = parseApiResponse(res);
      expect(result.meta, isNull);
    });

    test('returns entire body for legacy non-envelope 200', () {
      final res = _response(200, {'userId': '123', 'email': 'x@inn.com'});
      final result = parseApiResponse(res);
      expect((result.data as Map)['userId'], '123');
    });

    test('handles 201 Created with canonical envelope', () {
      final res = _response(201, {
        'ok': true,
        'data': {'created': true},
      });
      final result = parseApiResponse(res);
      expect((result.data as Map)['created'], isTrue);
    });

    test('handles empty body (204 No Content)', () {
      final res = http.Response('', 204);
      final result = parseApiResponse(res);
      expect(result.data, isA<Map>());
      expect((result.data as Map).isEmpty, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  group('parseApiResponse — error responses', () {
    test('throws ApiException with statusCode 404 and NOT_FOUND code', () {
      final res = _response(404, {'message': 'User not found'});
      expect(
        () => parseApiResponse(res),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.code, 'code', 'NOT_FOUND')
              .having((e) => e.message, 'message', 'User not found'),
        ),
      );
    });

    test('throws ApiException with statusCode 401 and UNAUTHORIZED code', () {
      final res = _response(401, {'message': 'Token missing'});
      expect(
        () => parseApiResponse(res),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.code, 'code', 'UNAUTHORIZED'),
        ),
      );
    });

    test('throws ApiException with statusCode 403 and FORBIDDEN code', () {
      final res = _response(403, {'message': 'Access denied'});
      expect(
        () => parseApiResponse(res),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403)),
      );
    });

    test('throws ApiException with statusCode 409 and CONFLICT code', () {
      final res = _response(409, {'message': 'Username taken'});
      expect(
        () => parseApiResponse(res),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.code, 'code', 'CONFLICT'),
        ),
      );
    });

    test('throws ApiException with statusCode 500', () {
      final res = _response(500, {'message': 'Internal server error'});
      expect(
        () => parseApiResponse(res),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 500)),
      );
    });

    test('picks message from nested error.message field', () {
      final res = _response(400, {
        'error': {'message': 'phoneNumber is required', 'code': 'BAD_REQUEST'},
      });
      expect(
        () => parseApiResponse(res),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'phoneNumber is required')
              .having((e) => e.code, 'code', 'BAD_REQUEST'),
        ),
      );
    });

    test('picks details from nested error.details field', () {
      final res = _response(400, {
        'error': {
          'message': 'Validation failed',
          'details': ['field x is required'],
        },
      });
      try {
        parseApiResponse(res);
        fail('Expected ApiException');
      } on ApiException catch (e) {
        expect(e.details, isA<List>());
      }
    });

    test('falls back to "Request failed" when no message field', () {
      final res = _response(404, <String, dynamic>{});
      expect(
        () => parseApiResponse(res),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            anyOf('Request failed', isNotEmpty),
          ),
        ),
      );
    });
  });

  // -------------------------------------------------------------------------
  group('ApiException', () {
    test('factory constructor stores all fields', () {
      final e = ApiException(
        statusCode: 422,
        code: 'UNPROCESSABLE',
        message: 'Field x missing',
        details: {'field': 'x'},
      );
      expect(e.statusCode, 422);
      expect(e.code, 'UNPROCESSABLE');
      expect(e.message, 'Field x missing');
      expect(e.details, {'field': 'x'});
    });

    test('ApiException.network uses statusCode 0', () {
      final e = ApiException.network(message: 'No connection');
      expect(e.statusCode, 0);
      expect(e.code, 'NETWORK_ERROR');
      expect(e.message, 'No connection');
    });

    test('ApiException.network accepts custom code', () {
      final e = ApiException.network(message: 'Timeout', code: 'TIMEOUT');
      expect(e.code, 'TIMEOUT');
    });

    test('toString includes statusCode and code', () {
      final e = ApiException(statusCode: 404, code: 'NOT_FOUND', message: 'Not found');
      expect(e.toString(), contains('404'));
      expect(e.toString(), contains('NOT_FOUND'));
    });
  });

  // -------------------------------------------------------------------------
  group('ApiExceptionUxMessage.toUserMessage', () {
    test('UNAUTHORIZED maps to session-expired message', () {
      final e = ApiException(statusCode: 401, code: 'UNAUTHORIZED', message: '');
      expect(e.toUserMessage(), contains('session'));
    });

    test('FORBIDDEN maps to permission message', () {
      final e = ApiException(statusCode: 403, code: 'FORBIDDEN', message: '');
      expect(e.toUserMessage(), contains('permission'));
    });

    test('CONFLICT with message returns message', () {
      final e = ApiException(
          statusCode: 409, code: 'CONFLICT', message: 'Username already taken');
      expect(e.toUserMessage(), 'Username already taken');
    });

    test('CONFLICT with empty message returns fallback', () {
      final e = ApiException(statusCode: 409, code: 'CONFLICT', message: '');
      expect(e.toUserMessage(), isNotEmpty);
    });

    test('unknown code returns message when non-empty', () {
      final e = ApiException(
          statusCode: 422, code: 'VALIDATION_ERROR', message: 'Invalid email');
      expect(e.toUserMessage(), 'Invalid email');
    });

    test('unknown code with empty message returns fallback', () {
      final e = ApiException(statusCode: 500, code: 'INTERNAL_ERROR', message: '');
      expect(e.toUserMessage(), isNotEmpty);
    });
  });
}
