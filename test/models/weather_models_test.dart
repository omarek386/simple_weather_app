import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/Features/home/models/astro.dart';
import 'package:weather_app/Features/home/models/condition.dart';
import 'package:weather_app/Features/home/models/day.dart';
import 'package:weather_app/Features/home/models/days.dart';
import 'package:weather_app/Features/home/models/forecast.dart';
import 'package:weather_app/Features/home/models/location.dart';
import 'package:weather_app/Features/home/models/weather_model.dart';
import 'package:weather_app/Features/search/models/auto_complete.dart';
import 'package:weather_app/Features/search/models/suggestions.dart';

import '../fixtures/weather_fixtures.dart';

void main() {
  group('Condition.fromJson', () {
    test('parses text and protocol-relative icon URL', () {
      final Condition condition = Condition.fromJson(<String, dynamic>{
        'text': 'Partly cloudy',
        'icon': '//cdn.weatherapi.com/weather/64x64/day/116.png',
      });

      expect(condition.text, 'Partly cloudy');
      expect(condition.icon, '//cdn.weatherapi.com/weather/64x64/day/116.png');
    });

    test('throws TypeError when required keys are missing or null', () {
      expect(
        () => Condition.fromJson(<String, dynamic>{'text': 'Sunny'}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Condition.fromJson(<String, dynamic>{'text': null, 'icon': '//x'}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Astro.fromJson', () {
    test('parses sunrise, sunset, moonrise, moonset, and moon_phase', () {
      final Astro astro = Astro.fromJson(<String, dynamic>{
        'sunrise': '06:15 AM',
        'sunset': '07:45 PM',
        'moonrise': '09:10 PM',
        'moonset': '07:30 AM',
        'moon_phase': 'Waxing Gibbous',
      });

      expect(astro.sunrise, '06:15 AM');
      expect(astro.sunset, '07:45 PM');
      expect(astro.moonrise, '09:10 PM');
      expect(astro.moonset, '07:30 AM');
      expect(astro.moonPhase, 'Waxing Gibbous');
    });

    test('throws TypeError when unused lunar fields are null/missing', () {
      expect(
        () => Astro.fromJson(<String, dynamic>{
          'sunrise': '06:15 AM',
          'sunset': '07:45 PM',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Day.fromJson', () {
    test('parses valid double temperatures, wind, rain chance, and condition',
        () {
      final Day day = Day.fromJson(<String, dynamic>{
        'maxtemp_c': 28.5,
        'mintemp_c': 16.2,
        'avgtemp_c': 22.4,
        'maxwind_kph': 18.7,
        'daily_chance_of_rain': 40,
        'condition': <String, dynamic>{
          'text': 'Sunny',
          'icon': '//cdn.weatherapi.com/weather/64x64/day/113.png',
        },
      });

      expect(day.maxTemp, 28.5);
      expect(day.minTemp, 16.2);
      expect(day.avgTemp, 22.4);
      expect(day.maxWind, 18.7);
      expect(day.willItRain, 40);
      expect(day.condition.text, 'Sunny');
    });

    test('parses negative and zero double temperatures', () {
      final Day day = Day.fromJson(<String, dynamic>{
        'maxtemp_c': 0.0,
        'mintemp_c': -12.5,
        'avgtemp_c': -6.2,
        'maxwind_kph': 0.0,
        'daily_chance_of_rain': 0,
        'condition': <String, dynamic>{
          'text': 'Clear',
          'icon': '//cdn.weatherapi.com/weather/64x64/night/113.png',
        },
      });

      expect(day.maxTemp, 0.0);
      expect(day.minTemp, -12.5);
      expect(day.avgTemp, -6.2);
      expect(day.willItRain, 0);
    });

    test(
        'throws TypeError when WeatherAPI returns integer JSON numbers for double fields (known parsing bug)',
        () {
      // In JSON decoded by dart:convert / Dio, whole numbers like `20` decode
      // as `int` rather than `double`. Day.fromJson assigns them directly to
      // `double` parameters without `.toDouble()`.
      expect(
        () => Day.fromJson(<String, dynamic>{
          'maxtemp_c': 20,
          'mintemp_c': 10.0,
          'avgtemp_c': 15.0,
          'maxwind_kph': 12.0,
          'daily_chance_of_rain': 25,
          'condition': <String, dynamic>{
            'text': 'Sunny',
            'icon': '//cdn.weatherapi.com/weather/64x64/day/113.png',
          },
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Location, Days, Forecast, and WeatherModel', () {
    test('parses complete multi-day WeatherAPI forecast fixture', () {
      final Map<String, dynamic> fixture = sampleForecastJson(
        city: 'Cairo',
        region: 'Al Qahirah',
        country: 'Egypt',
        dayCount: 3,
      );

      final WeatherModel model = WeatherModel.fromJson(fixture);

      expect(model.location.name, 'Cairo');
      expect(model.location.region, 'Al Qahirah');
      expect(model.location.country, 'Egypt');
      expect(model.forecast.days, hasLength(3));

      final Days firstDay = model.forecast.days.first;
      expect(firstDay.date, '2026-05-10');
      expect(firstDay.day.avgTemp, 22.4);
      expect(firstDay.day.maxTemp, 28.5);
      expect(firstDay.day.minTemp, 16.2);
      expect(firstDay.day.willItRain, 10);
      expect(firstDay.day.condition.text, 'Sunny');
      expect(firstDay.astro.sunrise, '05:50 AM');
      expect(firstDay.astro.sunset, '06:40 PM');
    });

    test('Forecast.fromJson handles empty forecastday array', () {
      final Forecast forecast = Forecast.fromJson(<String, dynamic>{
        'forecastday': <dynamic>[],
      });

      expect(forecast.days, isEmpty);
    });

    test('Forecast.fromJson throws TypeError when forecastday is null/missing',
        () {
      expect(
        () => Forecast.fromJson(<String, dynamic>{}),
        throwsA(isA<TypeError>()),
      );
    });

    test('WeatherModel.fromJson throws TypeError on API error envelope', () {
      expect(
        () => WeatherModel.fromJson(<String, dynamic>{
          'error': <String, dynamic>{
            'code': 1006,
            'message': 'No matching location found.',
          },
        }),
        throwsA(isA<TypeError>()),
      );
    });

    test('Location.fromJson throws TypeError when region is null', () {
      expect(
        () => Location.fromJson(<String, dynamic>{
          'name': 'Cairo',
          'country': 'Egypt',
          'region': null,
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('Suggestions and AutoComplete', () {
    test('AutoComplete.fromJson parses list of suggestions', () {
      final AutoComplete result =
          AutoComplete.fromJson(sampleAutoCompleteJson());

      expect(result.suggestions, hasLength(2));
      expect(result.suggestions[0].name, 'Alexandria');
      expect(result.suggestions[0].region, 'Al Iskandariyah');
      expect(result.suggestions[0].country, 'Egypt');
      expect(result.suggestions[0].lat, 31.2);
      expect(result.suggestions[0].lon, 29.92);
      expect(result.suggestions[0].url, 'alexandria-al-iskandariyah-egypt');
      expect(result.suggestions[1].country, 'United States of America');
      expect(result.suggestions[1].lon, -77.05);
    });

    test('AutoComplete.fromJson handles empty list', () {
      final AutoComplete result = AutoComplete.fromJson(<dynamic>[]);
      expect(result.suggestions, isEmpty);
    });

    test(
        'Suggestions.fromJson throws TypeError when lat/lon are integer JSON numbers (known parsing bug)',
        () {
      expect(
        () => Suggestions.fromJson(<String, dynamic>{
          'name': 'Quito',
          'region': 'Pichincha',
          'country': 'Ecuador',
          'lat': 0,
          'lon': -78.5,
          'url': 'quito-pichincha-ecuador',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
