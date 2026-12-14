import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/Features/home/models/forecast.dart';
import 'package:weather_app/Features/home/presentation/widgets/forecast_days.dart';
import 'package:weather_app/Features/home/presentation/widgets/show_data.dart';
import 'package:weather_app/Features/home/presentation/widgets/sun_rise_box.dart';
import 'package:weather_app/Features/home/presentation/widgets/sun_set_box.dart';
import 'package:weather_app/Features/home/presentation/widgets/title_box_widget.dart';
import 'package:weather_app/Features/home/presentation/widgets/today_status.dart';
import 'package:weather_app/core/Routes/app_router.dart';
import 'package:weather_app/core/Routes/routes.dart';

import '../fixtures/weather_fixtures.dart';

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 690);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = 0.75;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  group('Display formatting and home presentation widgets', () {
    testWidgets('TitleBoxWidget formats city, region/country, and Today label',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapWithScreenUtil(
          const Scaffold(
            body: TitleBoxWidget(city: 'Cairo', region: 'Egypt'),
          ),
        ),
      );

      // Current widget inserts a space before the comma: "$city , $region"
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is RichText && w.text.toPlainText() == 'Cairo , Egypt',
        ),
        findsOneWidget,
      );
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets(
        'TodayStatus formats rain chance (%) and min/max temperatures (° C)',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: TodayStatus(forecast: buildSampleForecast()),
          ),
        ),
      );

      expect(find.text('10%'), findsOneWidget);
      expect(find.text('16.2° C'), findsOneWidget);
      expect(find.text('28.5° C'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(3));
    });

    testWidgets('TodayStatus formats negative temperatures and high rain chance',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: TodayStatus(forecast: buildNegativeTempForecast()),
          ),
        ),
      );

      expect(find.text('85%'), findsOneWidget);
      expect(find.text('-14.8° C'), findsOneWidget);
      expect(find.text('-2.5° C'), findsOneWidget);
    });

    testWidgets(
        'TodayStatus triggers horizontal RenderFlex overflow on 360x690 with 1.3x accessibility text scaling (known layout bug)',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 690);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
      final FlutterExceptionHandler? originalOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = originalOnError);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: TodayStatus(forecast: buildNegativeTempForecast()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        errors.any(
          (FlutterErrorDetails d) =>
              d.exceptionAsString().contains('RenderFlex overflowed'),
        ),
        isTrue,
      );
    });

    testWidgets('SunRiseBox and SunSetBox display formatted astronomy times',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final Forecast forecast = buildSampleForecast();
      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: Column(
              children: <Widget>[
                SunRiseBox(forecast: forecast),
                SunSetBox(forecast: forecast),
              ],
            ),
          ),
        ),
      );

      expect(find.text('05:50 AM'), findsOneWidget);
      expect(find.text('06:40 PM'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(2));
    });

    testWidgets(
        'ForecastDays formats Avg/Max/Min ° C labels, dates, and https: icon URLs on 360x690 viewport',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.png();
      });

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          wrapWithScreenUtil(
            Scaffold(
              body: ForecastDays(forecast: buildSampleForecast(dayCount: 2)),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('2026-05-10'), findsOneWidget);
        expect(find.text('Avg: 22.4° C'), findsOneWidget);
        expect(find.text('Max: 28.5° C'), findsOneWidget);
        expect(find.text('Min: 16.2° C'), findsOneWidget);

        expect(find.text('2026-05-11'), findsOneWidget);
        expect(find.text('Avg: 23.4° C'), findsOneWidget);

        final Image firstIcon =
            tester.widgetList<Image>(find.byType(Image)).first;
        final NetworkImage provider = firstIcon.image as NetworkImage;
        expect(
          provider.url,
          'https://cdn.weatherapi.com/weather/64x64/day/113.png',
        );
      }, createHttpClient: overrides.createHttpClient);
    });

    testWidgets(
        'ForecastDays triggers RenderFlex overflow on 800x600 landscape/tablet viewport (known layout bug)',
        (WidgetTester tester) async {
      // On wider/shorter viewports (e.g., 800x600 tablet/web/landscape),
      // ScreenUtilInit(minTextAdapt: true) scales text larger than `150.h`
      // allows inside ForecastDays's fixed-height Column.
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
      final FlutterExceptionHandler? originalOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = originalOnError);

      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.png();
      });

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          wrapWithScreenUtil(
            Scaffold(
              body: ForecastDays(forecast: buildSampleForecast(dayCount: 1)),
            ),
          ),
        );
        await tester.pump();

        expect(
          errors.any(
            (FlutterErrorDetails d) =>
                d.exceptionAsString().contains('RenderFlex overflowed'),
          ),
          isTrue,
        );
      }, createHttpClient: overrides.createHttpClient);
    });

    testWidgets('ForecastDays renders safely when forecast.days is empty',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: ForecastDays(forecast: Forecast(days: <dynamic>[].cast())),
          ),
        ),
      );

      expect(find.byType(ListView), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets(
        'ShowData renders city, country, avg temperature, condition, and child cards',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      final FakeHttpOverrides overrides = FakeHttpOverrides((Uri _, String __) {
        return FakeHttpResponse.png();
      });

      await HttpOverrides.runZoned(() async {
        await tester.pumpWidget(
          wrapWithScreenUtil(
            Scaffold(
              body: ShowData(
                location: buildSampleLocation(),
                forecast: buildSampleForecast(dayCount: 2),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('22.4° C'), findsOneWidget);
        expect(find.text('Sunny'), findsOneWidget);
        expect(find.byType(TitleBoxWidget), findsOneWidget);
        expect(find.byType(TodayStatus), findsOneWidget);
        expect(find.byType(SunRiseBox), findsOneWidget);
        expect(find.byType(SunSetBox), findsOneWidget);
        expect(find.byType(ForecastDays), findsOneWidget);
      }, createHttpClient: overrides.createHttpClient);
    });

    testWidgets(
        'TodayStatus throws RangeError when forecast.days is empty (known bounds bug)',
        (WidgetTester tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        wrapWithScreenUtil(
          Scaffold(
            body: TodayStatus(forecast: Forecast(days: <dynamic>[].cast())),
          ),
        ),
      );

      final Object? exception = tester.takeException();
      expect(exception, isA<RangeError>());
    });
  });

  group('AppRouter', () {
    testWidgets(
        'returns fallback route view for unknown routes including unused splashScreen',
        (WidgetTester tester) async {
      final AppRouter router = AppRouter();
      final Route<dynamic> route = router.onGenerateRoute(
        const RouteSettings(name: Routes.splashScreen),
      );
      expect(route, isA<MaterialPageRoute<dynamic>>());

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) =>
                (route as MaterialPageRoute<dynamic>).builder(context),
          ),
        ),
      );

      expect(
        find.text('No route defined for ${Routes.splashScreen}'),
        findsOneWidget,
      );
    });
  });
}
