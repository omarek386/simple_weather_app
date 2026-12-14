import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:weather_app/Features/home/models/astro.dart';
import 'package:weather_app/Features/home/models/condition.dart';
import 'package:weather_app/Features/home/models/day.dart';
import 'package:weather_app/Features/home/models/days.dart';
import 'package:weather_app/Features/home/models/forecast.dart';
import 'package:weather_app/Features/home/models/location.dart';
import 'package:weather_app/Features/home/models/weather_model.dart';
import 'package:weather_app/Features/search/models/suggestions.dart';

/// Valid 1x1 transparent PNG bytes used to satisfy Image.network in widget tests
/// without performing any live network I/O.
final Uint8List kTransparentPngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

/// Realistic WeatherAPI `forecast.json` payload fixture (all doubles as double).
Map<String, dynamic> sampleForecastJson({
  String city = 'Cairo',
  String region = 'Al Qahirah',
  String country = 'Egypt',
  int dayCount = 3,
}) {
  final List<Map<String, dynamic>> forecastDays =
      List<Map<String, dynamic>>.generate(dayCount, (index) {
    final int dayNum = 10 + index;
    return <String, dynamic>{
      'date': '2026-05-$dayNum',
      'day': <String, dynamic>{
        'maxtemp_c': 28.5 + index,
        'mintemp_c': 16.2 + index,
        'avgtemp_c': 22.4 + index,
        'maxwind_kph': 18.7 + index,
        'daily_chance_of_rain': 10 * (index + 1),
        'condition': <String, dynamic>{
          'text': index == 0 ? 'Sunny' : 'Partly cloudy',
          'icon': '//cdn.weatherapi.com/weather/64x64/day/113.png',
        },
      },
      'astro': <String, dynamic>{
        'sunrise': '05:5$index AM',
        'sunset': '06:4$index PM',
        'moonrise': '09:10 PM',
        'moonset': '07:30 AM',
        'moon_phase': 'Waxing Gibbous',
      },
    };
  });

  return <String, dynamic>{
    'location': <String, dynamic>{
      'name': city,
      'region': region,
      'country': country,
      'lat': 30.05,
      'lon': 31.25,
    },
    'current': <String, dynamic>{
      'temp_c': 24.0,
    },
    'forecast': <String, dynamic>{
      'forecastday': forecastDays,
    },
  };
}

/// Realistic WeatherAPI `search.json` payload fixture.
List<Map<String, dynamic>> sampleAutoCompleteJson() => <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1001,
        'name': 'Alexandria',
        'region': 'Al Iskandariyah',
        'country': 'Egypt',
        'lat': 31.2,
        'lon': 29.92,
        'url': 'alexandria-al-iskandariyah-egypt',
      },
      <String, dynamic>{
        'id': 1002,
        'name': 'Alexandria',
        'region': 'Virginia',
        'country': 'United States of America',
        'lat': 38.8,
        'lon': -77.05,
        'url': 'alexandria-virginia-united-states-of-america',
      },
    ];

Location buildSampleLocation({
  String name = 'Cairo',
  String region = 'Al Qahirah',
  String country = 'Egypt',
}) =>
    Location(name: name, region: region, country: country);

Forecast buildSampleForecast({int dayCount = 3}) =>
    WeatherModel.fromJson(sampleForecastJson(dayCount: dayCount)).forecast;

Forecast buildNegativeTempForecast() => Forecast(
      days: <Days>[
        Days(
          date: '2026-01-15',
          day: Day(
            maxTemp: -2.5,
            minTemp: -14.8,
            avgTemp: -8.3,
            maxWind: 24.0,
            willItRain: 85,
            condition: Condition(
              text: 'Heavy snow',
              icon: '//cdn.weatherapi.com/weather/64x64/day/338.png',
            ),
          ),
          astro: Astro(
            sunrise: '08:12 AM',
            sunset: '04:05 PM',
            moonrise: '02:00 PM',
            moonset: '03:15 AM',
            moonPhase: 'Full Moon',
          ),
        ),
      ],
    );

List<Suggestions> buildSampleSuggestions() => sampleAutoCompleteJson()
    .map((Map<String, dynamic> e) => Suggestions.fromJson(e))
    .toList();

/// Wraps a widget under test in `ScreenUtilInit` + `MaterialApp` matching `MyApp`.
Widget wrapWithScreenUtil(
  Widget child, {
  Size designSize = const Size(360, 690),
  RouteFactory? onGenerateRoute,
}) {
  return ScreenUtilInit(
    designSize: designSize,
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (_, __) => MaterialApp(
      home: child,
      onGenerateRoute: onGenerateRoute,
    ),
  );
}

typedef FakeHttpHandler = FakeHttpResponse Function(Uri uri, String method);

class FakeHttpResponse {
  const FakeHttpResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.headers = const <String, String>{},
  });

  factory FakeHttpResponse.json(
    Object payload, {
    int statusCode = 200,
  }) =>
      FakeHttpResponse(
        statusCode: statusCode,
        bodyBytes: Uint8List.fromList(utf8.encode(jsonEncode(payload))),
        headers: const <String, String>{
          HttpHeaders.contentTypeHeader: 'application/json; charset=utf-8',
        },
      );

  factory FakeHttpResponse.png() => FakeHttpResponse(
        statusCode: 200,
        bodyBytes: kTransparentPngBytes,
        headers: const <String, String>{
          HttpHeaders.contentTypeHeader: 'image/png',
        },
      );

  final int statusCode;
  final Uint8List bodyBytes;
  final Map<String, String> headers;
}

/// Offline `HttpOverrides` that intercepts all `dart:io` `HttpClient` calls
/// (both `Dio` via `IOHttpClientAdapter` and Flutter's `Image.network`).
class FakeHttpOverrides extends HttpOverrides {
  FakeHttpOverrides(this.handler);

  final FakeHttpHandler handler;
  final List<Uri> requestedUris = <Uri>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(handler, requestedUris);
  }
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this._handler, this._requestedUris);

  final FakeHttpHandler _handler;
  final List<Uri> _requestedUris;

  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    _requestedUris.add(url);
    return _FakeHttpClientRequest(url, method, _handler);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.uri, this.method, this._handler);

  @override
  final Uri uri;

  @override
  final String method;

  final FakeHttpHandler _handler;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async {
    final FakeHttpResponse response = _handler(uri, method);
    return _FakeHttpClientResponse(response);
  }

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this._response);

  final FakeHttpResponse _response;
  late final _FakeHttpHeaders _headers = _FakeHttpHeaders(_response.headers);

  @override
  int get statusCode => _response.statusCode;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Error';

  @override
  int get contentLength => _response.bodyBytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  List<RedirectInfo> get redirects => const <RedirectInfo>[];

  @override
  HttpHeaders get headers => _headers;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[_response.bodyBytes])
        .listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  _FakeHttpHeaders([Map<String, String>? initial]) {
    if (initial != null) {
      initial.forEach((String k, String v) {
        _values[k.toLowerCase()] = <String>[v];
      });
    }
  }

  final Map<String, List<String>> _values = <String, List<String>>{};

  @override
  List<String>? operator [](String name) => _values[name.toLowerCase()];

  @override
  String? value(String name) {
    final List<String>? list = _values[name.toLowerCase()];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = <String>[value.toString()];
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _values.putIfAbsent(name.toLowerCase(), () => <String>[]).add('$value');
  }

  @override
  void remove(String name, Object value) {
    _values[name.toLowerCase()]?.remove(value.toString());
  }

  @override
  void removeAll(String name) {
    _values.remove(name.toLowerCase());
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }

  @override
  ContentType? get contentType {
    final String? raw = value(HttpHeaders.contentTypeHeader);
    return raw == null ? null : ContentType.parse(raw);
  }

  @override
  set contentType(ContentType? value) {
    if (value == null) {
      removeAll(HttpHeaders.contentTypeHeader);
    } else {
      set(HttpHeaders.contentTypeHeader, value.toString());
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
