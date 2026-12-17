import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/Features/search/models/suggestions.dart';
import 'package:weather_app/core/constants/api_constants.dart';
import 'package:weather_app/core/services/weather_api.dart';

import '../fixtures/weather_fixtures.dart';

typedef AdapterHandler = Future<ResponseBody> Function(RequestOptions options);

/// Minimal offline Dio `HttpClientAdapter` for deterministic API tests.
class _FakeDioAdapter implements HttpClientAdapter {
  _FakeDioAdapter(this._handler);

  final AdapterHandler _handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object payload, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('WeatherApi.getWeather', () {
    test('requests forecast.json with expected parameters and returns payload',
        () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(sampleForecastJson(city: 'London', dayCount: 3));
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      final Map<String, dynamic> data = await api.getWeather('London', 7);

      expect(adapter.requests, hasLength(1));
      final RequestOptions req = adapter.requests.single;
      expect(req.method, 'GET');
      expect(req.path, startsWith('$baseUrl/$forecast?'));
      expect(req.uri.queryParameters['q'], 'London');
      expect(req.uri.queryParameters['days'], '7');
      expect(req.uri.queryParameters['aqi'], 'no');
      expect(req.uri.queryParameters['alerts'], 'no');
      expect(data['location']['name'], 'London');
      expect((data['forecast']['forecastday'] as List<dynamic>), hasLength(3));
    });

    test(
        'interpolates raw city string into path instead of Dio queryParameters (known URL-encoding risk)',
        () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(sampleForecastJson(city: 'New York'));
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      await api.getWeather('New York&extra=1', 3);

      final RequestOptions req = adapter.requests.single;
      // Because WeatherApi uses string interpolation instead of queryParameters,
      // `&extra=1` is parsed as an extra query parameter rather than part of `q`.
      expect(req.queryParameters, isEmpty);
      expect(req.uri.queryParameters['extra'], '1');
    });

    test('wraps DioException (HTTP 401/400/500) in Exception', () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(
          <String, dynamic>{
            'error': <String, dynamic>{
              'code': 2008,
              'message': 'API key has been disabled.',
            },
          },
          statusCode: 403,
        );
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      await expectLater(
        () => api.getWeather('London', 14),
        throwsA(isA<Exception>()),
      );
    });

    test('wraps DioException timeout in Exception', () async {
      final _FakeDioAdapter adapter =
          _FakeDioAdapter((RequestOptions options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          message: 'Connection timed out',
        );
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      await expectLater(
        () => api.getWeather('Cairo', 3),
        throwsA(
          isA<Exception>().having(
            (Exception e) => e.toString(),
            'message',
            contains('Connection timed out'),
          ),
        ),
      );
    });

    test('wraps non-Map response body type failure in Exception', () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return ResponseBody.fromString(
          'plain text error',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>['text/plain'],
          },
        );
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      await expectLater(
        () => api.getWeather('Cairo', 3),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('WeatherApi.autoCompleteSearch', () {
    test('requests search.json and parses List<Suggestions>', () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(sampleAutoCompleteJson());
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      final List<Suggestions> results =
          await api.autoCompleteSearch('Alexandria');

      expect(adapter.requests, hasLength(1));
      final RequestOptions req = adapter.requests.single;
      expect(req.path, startsWith('$baseUrl/$autoCompleteUrl?'));
      expect(req.uri.queryParameters['q'], 'Alexandria');
      expect(results, hasLength(2));
      expect(results.first.name, 'Alexandria');
      expect(results.first.country, 'Egypt');
    });

    test('returns empty list when API responds with empty JSON array',
        () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(<dynamic>[]);
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      final List<Suggestions> results = await api.autoCompleteSearch('zzzzz');
      expect(results, isEmpty);
    });

    test('wraps DioException in Exception on HTTP error', () async {
      final _FakeDioAdapter adapter = _FakeDioAdapter((RequestOptions _) async {
        return _jsonResponse(
          <String, dynamic>{
            'error': <String, dynamic>{'code': 1003, 'message': 'Missing q'},
          },
          statusCode: 400,
        );
      });
      final Dio dio = Dio()..httpClientAdapter = adapter;
      final WeatherApi api = WeatherApi(dio: dio);

      await expectLater(
        () => api.autoCompleteSearch(''),
        throwsA(isA<Exception>()),
      );
    });
  });
}
