import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/logic/weather_cubit.dart';

import '../fixtures/weather_fixtures.dart';

void main() {
  group('WeatherCubit initial state & controller helpers', () {
    late WeatherCubit cubit;

    setUp(() {
      cubit = WeatherCubit();
    });

    tearDown(() async {
      cubit.searchController.dispose();
      await cubit.close();
    });

    test('starts in WeatherInitial with empty suggestions and controller', () {
      expect(cubit.state, isA<WeatherInitial>());
      expect(cubit.suggestions, isEmpty);
      expect(cubit.searchController.text, isEmpty);
    });

    test('setSearchController updates searchController.text', () {
      cubit.setSearchController = 'Alexandria';
      expect(cubit.searchController.text, 'Alexandria');
    });
  });

  group('WeatherCubit.getWeather (offline via FakeHttpOverrides)', () {
    test('defaults empty query to "london" and emits WeatherLoading then WeatherLoaded',
        () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri uri, String _) {
        return FakeHttpResponse.json(
          sampleForecastJson(city: 'London', country: 'United Kingdom'),
        );
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        final List<WeatherState> emitted = <WeatherState>[];
        final sub = cubit.stream.listen(emitted.add);

        await cubit.getWeather();
        await Future<void>.delayed(Duration.zero);

        expect(overrides.requestedUris, hasLength(1));
        expect(overrides.requestedUris.single.queryParameters['q'], 'london');
        expect(overrides.requestedUris.single.queryParameters['days'], '14');
        expect(emitted, hasLength(2));
        expect(emitted[0], isA<WeatherLoading>());
        expect(emitted[1], isA<WeatherLoaded>());

        final WeatherLoaded loaded = emitted[1] as WeatherLoaded;
        expect(loaded.location.name, 'London');
        expect(loaded.forecast.days, hasLength(3));

        await sub.cancel();
        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test('uses searchController.text and custom days argument when provided',
        () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri uri, String _) {
        return FakeHttpResponse.json(
          sampleForecastJson(city: 'Cairo', dayCount: 2),
        );
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        cubit.setSearchController = 'Cairo';

        await cubit.getWeather(days: 5);

        expect(overrides.requestedUris.single.queryParameters['q'], 'Cairo');
        expect(overrides.requestedUris.single.queryParameters['days'], '5');
        expect(cubit.state, isA<WeatherLoaded>());
        expect((cubit.state as WeatherLoaded).location.name, 'Cairo');

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test('emits WeatherLoading then WeatherError on HTTP failure', () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.json(
          <String, dynamic>{'error': <String, dynamic>{'message': 'Unauthorized'}},
          statusCode: 401,
        );
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        final List<WeatherState> emitted = <WeatherState>[];
        final sub = cubit.stream.listen(emitted.add);

        await cubit.getWeather();
        await Future<void>.delayed(Duration.zero);

        expect(emitted, hasLength(2));
        expect(emitted[0], isA<WeatherLoading>());
        expect(emitted[1], isA<WeatherError>());
        expect((emitted[1] as WeatherError).message, isNotEmpty);

        await sub.cancel();
        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test('emits WeatherError when payload has integer temperatures (model TypeError)',
        () async {
      final Map<String, dynamic> badPayload = sampleForecastJson();
      final List<dynamic> days =
          badPayload['forecast']['forecastday'] as List<dynamic>;
      (days.first as Map<String, dynamic>)['day']['avgtemp_c'] = 22;

      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.json(badPayload);
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        await cubit.getWeather();

        expect(cubit.state, isA<WeatherError>());
        expect((cubit.state as WeatherError).message, contains('int'));

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('WeatherCubit.searchAutoComplete (offline via FakeHttpOverrides)', () {
    test('defaults empty query to "New York" and emits AutoCompleteLoaded',
        () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.json(sampleAutoCompleteJson());
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();

        await cubit.searchAutoComplete();

        expect(overrides.requestedUris, hasLength(1));
        expect(overrides.requestedUris.single.queryParameters['q'], 'New York');
        expect(cubit.state, isA<AutoCompleteLoaded>());
        expect(cubit.suggestions, hasLength(2));
        expect((cubit.state as AutoCompleteLoaded).suggestions, hasLength(2));

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test('uses searchController.text when non-empty', () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.json(sampleAutoCompleteJson());
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        cubit.setSearchController = 'Alex';

        await cubit.searchAutoComplete();

        expect(overrides.requestedUris.single.queryParameters['q'], 'Alex');
        expect(cubit.state, isA<AutoCompleteLoaded>());

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test(
        'replaces WeatherLoaded state with AutoCompleteLoaded on shared cubit (known state-clobbering bug)',
        () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri uri, String _) {
        if (uri.path.endsWith('search.json')) {
          return FakeHttpResponse.json(sampleAutoCompleteJson());
        }
        return FakeHttpResponse.json(sampleForecastJson(city: 'Cairo'));
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        await cubit.getWeather();
        expect(cubit.state, isA<WeatherLoaded>());

        cubit.setSearchController = 'Alex';
        await cubit.searchAutoComplete();

        // Because forecast and autocomplete share one WeatherCubit state,
        // typing in SearchScreen overwrites WeatherLoaded with AutoCompleteLoaded.
        expect(cubit.state, isA<AutoCompleteLoaded>());

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });

    test('emits WeatherError when autocomplete HTTP request fails', () async {
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.json(
          <String, dynamic>{'error': <String, dynamic>{'message': 'Bad request'}},
          statusCode: 400,
        );
      });

      await HttpOverrides.runZoned(() async {
        final WeatherCubit cubit = WeatherCubit();
        cubit.setSearchController = 'Alex';

        await cubit.searchAutoComplete();

        expect(cubit.state, isA<WeatherError>());

        cubit.searchController.dispose();
        await cubit.close();
      }, createHttpClient: overrides.createHttpClient);
    });
  });
}
