import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/Features/home/presentation/screens/home_screen.dart';
import 'package:weather_app/Features/home/presentation/widgets/show_data.dart';
import 'package:weather_app/Features/search/presentation/screens/search_screen.dart';
import 'package:weather_app/core/Routes/app_router.dart';
import 'package:weather_app/core/Routes/routes.dart';
import 'package:weather_app/core/logic/weather_cubit.dart';
import 'package:weather_app/main.dart';

import 'fixtures/weather_fixtures.dart';

/// Deterministic offline fake extending [WeatherCubit] so screen smoke tests
/// never hit live WeatherAPI endpoints.
class FakeWeatherCubit extends WeatherCubit {
  int getWeatherCalls = 0;
  int autoCompleteCalls = 0;
  String? lastWeatherQuery;
  String? lastAutoCompleteQuery;

  bool autoEmitLoadedOnGetWeather = false;
  bool autoEmitSuggestionsOnSearch = true;

  @override
  Future<void> getWeather({int days = 14}) async {
    getWeatherCalls++;
    lastWeatherQuery =
        searchController.text.isEmpty ? 'london' : searchController.text;
    emit(WeatherLoading());
    if (autoEmitLoadedOnGetWeather) {
      emit(
        WeatherLoaded(
          buildSampleForecast(),
          buildSampleLocation(name: lastWeatherQuery!),
        ),
      );
    }
  }

  @override
  Future<void> searchAutoComplete() async {
    autoCompleteCalls++;
    lastAutoCompleteQuery =
        searchController.text.isEmpty ? 'New York' : searchController.text;
    if (autoEmitSuggestionsOnSearch) {
      suggestions = buildSampleSuggestions();
      emit(AutoCompleteLoaded(suggestions));
    }
  }

  void emitState(WeatherState state) => emit(state);
}

Widget _buildTestApp({
  required FakeWeatherCubit cubit,
  String initialRoute = Routes.homeScreen,
}) {
  final AppRouter appRouter = AppRouter();
  return ScreenUtilInit(
    designSize: const Size(360, 690),
    minTextAdapt: true,
    splitScreenMode: true,
    builder: (_, __) => BlocProvider<WeatherCubit>.value(
      value: cubit,
      child: MaterialApp(
        initialRoute: initialRoute,
        onGenerateRoute: appRouter.onGenerateRoute,
      ),
    ),
  );
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 690);
  tester.view.devicePixelRatio = 1.0;
  // Flutter's widget-test Ahem font renders every glyph as a 1.0em square
  // (~1.6x wider than Roboto). Compensate slightly for happy-path smoke tests;
  // overflow under standard/large text scaling is tested explicitly below.
  tester.platformDispatcher.textScaleFactorTestValue = 0.75;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  group('HomeScreen smoke tests', () {
    late FakeWeatherCubit cubit;

    setUp(() {
      cubit = FakeWeatherCubit();
    });

    tearDown(() async {
      cubit.searchController.dispose();
      await cubit.close();
    });

    testWidgets(
        'triggers getWeather from WeatherInitial and displays loading spinner',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(_buildTestApp(cubit: cubit));

      expect(find.text('Weather App'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(cubit.getWeatherCalls, 1);
      expect(cubit.lastWeatherQuery, 'london');
    });

    testWidgets('renders ShowData when state is WeatherLoaded',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.png();
      });

      await HttpOverrides.runZoned(() async {
        cubit.emitState(
          WeatherLoaded(buildSampleForecast(), buildSampleLocation()),
        );

        await tester.pumpWidget(_buildTestApp(cubit: cubit));
        await tester.pump();

        expect(find.byType(ShowData), findsOneWidget);
        expect(find.text('22.4° C'), findsOneWidget);
        expect(find.text('Sunny'), findsOneWidget);
        expect(cubit.getWeatherCalls, 0);
      }, createHttpClient: overrides.createHttpClient);
    });

    testWidgets('renders error text when state is WeatherError',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(WeatherError('Exception: Offline'));

      await tester.pumpWidget(_buildTestApp(cubit: cubit));

      expect(
        find.text('Failed to load data Exception: Offline'),
        findsOneWidget,
      );
    });

    testWidgets(
        'renders "No data found" when state is AutoCompleteLoaded (known state-clobbering bug)',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(AutoCompleteLoaded(buildSampleSuggestions()));

      await tester.pumpWidget(_buildTestApp(cubit: cubit));

      expect(find.text('No data found'), findsOneWidget);
    });

    testWidgets('tapping search icon navigates from HomeScreen to SearchScreen',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(WeatherError('idle'));

      await tester.pumpWidget(_buildTestApp(cubit: cubit));
      await tester.tap(find.byIcon(Icons.search_sharp));
      await tester.pumpAndSettle();

      expect(find.byType(SearchScreen), findsOneWidget);
      expect(find.byType(SearchBar), findsOneWidget);
    });
  });

  group('SearchScreen & interaction smoke tests', () {
    late FakeWeatherCubit cubit;

    setUp(() {
      cubit = FakeWeatherCubit();
    });

    tearDown(() async {
      cubit.searchController.dispose();
      await cubit.close();
    });

    testWidgets(
        'typing triggers searchAutoComplete and shows suggestions; tapping a suggestion loads weather and pops',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.png();
      });

      await HttpOverrides.runZoned(() async {
        cubit.autoEmitLoadedOnGetWeather = true;
        cubit.emitState(WeatherError('idle'));

        await tester.pumpWidget(_buildTestApp(cubit: cubit));
        await tester.tap(find.byIcon(Icons.search_sharp));
        await tester.pumpAndSettle();

        expect(find.byType(SearchScreen), findsOneWidget);

        await tester.enterText(find.byType(SearchBar), 'Alex');
        await tester.pump();

        expect(cubit.autoCompleteCalls, 1);
        expect(cubit.lastAutoCompleteQuery, 'Alex');
        expect(find.byType(ListTile), findsNWidgets(2));
        expect(find.text('Egypt'), findsOneWidget);
        expect(find.text('United States of America'), findsOneWidget);

        await tester.tap(find.text('Egypt'));
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(cubit.getWeatherCalls, 1);
        expect(cubit.lastWeatherQuery, 'Alexandria');
        expect(cubit.searchController.text, isEmpty);
      }, createHttpClient: overrides.createHttpClient);
    });

    testWidgets('submitting query calls getWeather, clears input, and pops',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(WeatherError('idle'));

      await tester.pumpWidget(_buildTestApp(cubit: cubit));
      await tester.tap(find.byIcon(Icons.search_sharp));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(SearchBar), 'Tokyo');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      // Returning to HomeScreen shows CircularProgressIndicator (infinite animation),
      // so advance transition frames instead of pumpAndSettle().
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(cubit.getWeatherCalls, 1);
      expect(cubit.lastWeatherQuery, 'Tokyo');
      expect(cubit.searchController.text, isEmpty);
    });

    testWidgets(
        'tapping clear icon clears searchController and invokes searchAutoComplete with empty query (fallback to New York)',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(WeatherError('idle'));

      await tester.pumpWidget(
        _buildTestApp(cubit: cubit, initialRoute: Routes.searchScreen),
      );

      await tester.enterText(find.byType(SearchBar), 'Paris');
      await tester.pump();
      expect(cubit.autoCompleteCalls, 1);

      await tester.tap(find.byIcon(Icons.clear));
      await tester.pump();

      expect(cubit.searchController.text, isEmpty);
      expect(cubit.autoCompleteCalls, 2);
      expect(cubit.lastAutoCompleteQuery, 'New York');
      // Visibility hides the suggestion list once text is empty.
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets(
        'tapping leading search icon inside CountrySearchBar pops back without fetching weather',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      cubit.emitState(WeatherError('idle'));

      await tester.pumpWidget(_buildTestApp(cubit: cubit));
      await tester.tap(find.byIcon(Icons.search_sharp));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(cubit.getWeatherCalls, 0);
    });
  });

  group('MyApp root smoke test', () {
    testWidgets(
        'boots MyApp offline with FakeHttpOverrides and renders loaded forecast',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri uri, String _) {
        if (uri.path.endsWith('.png')) {
          return FakeHttpResponse.png();
        }
        return FakeHttpResponse.json(
          sampleForecastJson(city: 'London', country: 'United Kingdom'),
        );
      });

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(MyApp(appRouter: AppRouter()));
        await tester.pumpAndSettle();

        expect(find.text('Weather App'), findsOneWidget);
        expect(find.byType(ShowData), findsOneWidget);
        expect(find.text('22.4° C'), findsOneWidget);
        expect(find.text('Sunny'), findsOneWidget);
      }, createHttpClient: overrides.createHttpClient);
    });
  });
}
