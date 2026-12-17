# Deep Code Review — Simple Weather App (`omarek386/simple_weather_app`)

> **Scope & Policy**
> This review is a strictly factual, file-by-file audit of the repository's Flutter application code (`lib/` — 28 Dart files), tests (`test/`), bundled assets (`assets/`), package manifest (`pubspec.yaml`, `analysis_options.yaml`), and platform configurations (`android/`, `ios/`, `macos/`, `web/`).
> - **No application code under `lib/` was modified** in this branch.
> - All remediation items are explicitly labeled as **Suggestions**.
> - No API keys or secrets are printed anywhere in this document.

---

## Executive Summary

The codebase establishes a clean, approachable Flutter layout separating `lib/core/` from `lib/Features/home/` and `lib/Features/search/`, using `flutter_bloc` (`Cubit`), `dio`, and `flutter_screenutil`. However, file-by-file inspection and automated offline tests revealed several concrete reliability, security, layout, and accessibility defects:

1. **Transport & API-key risks**: `baseUrl` uses cleartext `http://` (`lib/core/constants/api_constants.dart:2`), `apiKey` lives in a git-tracked Dart file (`lib/core/constants/api_constants.dart:1`), query strings are built by raw string interpolation without URL encoding (`lib/core/services/weather_api.dart:13,26`), and `android/app/src/main/AndroidManifest.xml` omits `android.permission.INTERNET` (while macOS entitlements omit `com.apple.security.network.client`).
2. **State clobbering & Cubit lifecycle bugs**: `HomeScreen` and `SearchScreen` share a single `WeatherCubit` state stream; typing in `SearchScreen` emits `AutoCompleteLoaded`, so navigating back blanks `HomeScreen` to `"No data found"` (`lib/Features/home/presentation/screens/home_screen.dart:59-63`). `HomeScreen` also fires `getWeather()` inside `build()` (`home_screen.dart:39`), and `WeatherCubit` creates a new `Dio()` per request and never disposes `searchController` (`lib/core/logic/weather_cubit.dart:19,27,44`).
3. **Model parsing crashes (reproduced by unit tests)**: `Day.fromJson` (`lib/Features/home/models/day.dart:22-25`) and `Suggestions.fromJson` (`lib/Features/search/models/suggestions.dart:23-24`) assign JSON numbers directly to `double` without `.toDouble()`, throwing `TypeError` whenever JSON encodes whole numbers as `int`.
4. **UI bounds & layout overflows (reproduced by widget tests)**:
   - Empty `forecast.days` throws `RangeError` across `ShowData`, `TodayStatus`, `SunRiseBox`, and `SunSetBox`.
   - `ForecastDays` triggers a vertical `RenderFlex` overflow (114–115 px) on wider/landscape viewports such as `800×600` (`lib/Features/home/presentation/widgets/forecast_days.dart:31`).
   - `TodayStatus` triggers a horizontal `RenderFlex` overflow on the app's `360×690` design size under `1.3×` accessibility text scaling (`lib/Features/home/presentation/widgets/today_status.dart:19`).
5. **Accessibility gaps**: White text on `#4EA3DB` (~2.9:1 contrast) and on `MyContainer`'s translucent white overlay (~2.1:1 contrast) falls below WCAG AA (4.5:1), icon buttons lack tooltips, weather/astronomy images lack semantic labels, and `TitleBoxWidget` uses `RichText` instead of `Text.rich`.

---

## 1. Architecture & State Management

### Current Structure

- **Entry point (`lib/main.dart`)**: Wraps `MaterialApp` inside `BlocProvider(create: (_) => WeatherCubit())` inside `ScreenUtilInit.builder` (`lib/main.dart:21-34`) with `designSize: const Size(360, 690)`, `minTextAdapt: true`, `splitScreenMode: true`. No `ThemeData` is configured.
- **Routing (`lib/core/Routes/app_router.dart`, `lib/core/Routes/routes.dart`, `lib/core/extensions/navigation.dart`)**:
  - Handles `Routes.homeScreen` (`'/'`) and `Routes.searchScreen` (`'/search_screen'`) plus a fallback `Scaffold` displaying `'No route defined for ${settings.name}'` (`app_router.dart:16-22`).
  - `Routes.splashScreen` (`routes.dart:3`) is unused and falls through to the unknown-route screen (verified in `test/presentation/formatting_and_widgets_test.dart`).
  - Commented-out dead code remains in `app_router.dart:7,14-15`.
  - `Navigation.navigateToAndRemoveUntil` and `Navigation.navigateToAndReplace` (`navigation.dart:8-14`) are unused; `navigateTo` returns `void` instead of `Future<T?>`, discarding popped results.
  - Directory casing mixes PascalCase (`lib/core/Routes/`, `lib/Features/`) with lowercase folders (`core/`, `home/`, `search/`), deviating from Dart's `lowercase_with_underscores` convention.

### State Management Findings (`lib/core/logic/weather_cubit.dart`, `lib/core/logic/weather_state.dart`)

| # | Finding | Evidence | Impact |
| :--- | :--- | :--- | :--- |
| 1.1 | **Single state stream clobbers `HomeScreen`** — `WeatherCubit` emits both forecast states (`WeatherLoaded`) and search states (`AutoCompleteLoaded`) on one cubit. Typing in `SearchScreen` overwrites `WeatherLoaded` with `AutoCompleteLoaded`; navigating back causes `HomeScreen`'s `BlocBuilder` to hit its `else` branch and show `'No data found'`. | `lib/core/logic/weather_cubit.dart:42-51`<br>`lib/Features/home/presentation/screens/home_screen.dart:36-64`<br>Verified in `test/logic/weather_cubit_test.dart` & `test/widget_test.dart` | High — normal user flow (open search, type, go back) destroys loaded weather UI. |
| 1.2 | **Side effect inside `build()`** — `HomeScreen` invokes `context.read<WeatherCubit>().getWeather()` directly inside `BlocBuilder.builder` when `state is WeatherInitial`. | `lib/Features/home/presentation/screens/home_screen.dart:37-40` | Medium — violates Flutter/BLoC purity; can double-fire during rebuilds before async transitions settle. |
| 1.3 | **No dependency injection in `WeatherCubit`** — `WeatherApi(dio: Dio())` is instantiated inline in both `getWeather()` and `searchAutoComplete()`. | `lib/core/logic/weather_cubit.dart:27,44` | High — blocks constructor mocking, prevents shared Dio configuration/interceptors, and allocates a new HTTP client per request. |
| 1.4 | **UI controller owned by Cubit & leaked** — `SearchController searchController = SearchController()` couples business logic to `package:flutter/material.dart` and is never disposed in an overridden `close()` method. | `lib/core/logic/weather_cubit.dart:5,19` | Medium — resource leak on Cubit disposal; breaks clean separation between UI and logic layers. |
| 1.5 | **Mutable `suggestions` field bypasses state** — `WeatherCubit.suggestions` is mutated directly, and `SuggestionsBox` reads `context.read<WeatherCubit>().suggestions` instead of `AutoCompleteLoaded.suggestions`. `SearchScreen`'s `BlocBuilder` completely ignores its `state` parameter. | `lib/core/logic/weather_cubit.dart:20,44-47`<br>`lib/Features/search/presentation/screens/search_screen.dart:26-38`<br>`lib/Features/search/presentation/widgets/suggestions_box.dart:18-29` | Medium — state payload is redundant and UI does not react cleanly to loading/error/empty search states. |
| 1.6 | **Inconsistent empty-input fallbacks & clear-button side effect** — `getWeather()` falls back to `'london'` when `searchController.text.isEmpty`, while `searchAutoComplete()` falls back to `'New York'`. Tapping the clear button in `CountrySearchBar` clears the field and immediately calls `searchAutoComplete()`, triggering a network request for `'New York'` while `SuggestionsBox` hides itself. | `lib/core/logic/weather_cubit.dart:28,45`<br>`lib/Features/search/presentation/widgets/country_search_bar.dart:16-19`<br>`lib/Features/search/presentation/widgets/suggestions_box.dart:15`<br>Verified in `test/widget_test.dart` | Medium — unexpected network call and inconsistent UX. |
| 1.7 | **Fragile synchronous ordering between `getWeather()` and `searchController.clear()`** — Both `CountrySearchBar.onSubmitted` and `SuggestionsBox.onTap` call `getWeather()` (unawaited) followed immediately by `searchController.clear()`. This only works because `searchController.text` is evaluated synchronously before the first `await` in `getWeather()`. | `lib/Features/search/presentation/widgets/country_search_bar.dart:34-35`<br>`lib/Features/search/presentation/widgets/suggestions_box.dart:28-31`<br>`lib/core/logic/weather_cubit.dart:27-29` | Medium — any async operation inserted before reading `searchController.text` will silently reset queries to `'london'`. |
| 1.8 | **No `isClosed` guard before `emit()`** — If `WeatherCubit` closes while an HTTP call is in flight, the awaited `emit(...)` throws `StateError`. | `lib/core/logic/weather_cubit.dart:36,38,47,49` | Medium — unhandled async exception during teardown. |
| 1.9 | **Unthrottled autocomplete race condition** — Every keystroke dispatches a concurrent `searchAutoComplete()` call with no debounce and no cancellation; slower earlier responses can overwrite newer results. | `lib/Features/search/presentation/widgets/country_search_bar.dart:30-32`<br>`lib/core/logic/weather_cubit.dart:42-51` | Medium — stale autocomplete lists and unnecessary API quota usage. |
| 1.10 | **No value equality on `WeatherState` & static-analysis lints** — `WeatherState` subclasses do not override `==`/`hashCode`. `weather_cubit.dart` imports undeclared transitive packages `package:bloc/bloc.dart` (`depend_on_referenced_packages`) and `package:meta/meta.dart` (`unnecessary_import`, `depend_on_referenced_packages`). `setSearchController` is a non-idiomatic setter name, and `dart:developer` `log()` calls remain in production paths (logging `[Instance of 'Days']`). | `lib/core/logic/weather_cubit.dart:1,3,6,21,34`<br>`lib/core/logic/weather_state.dart:3-24`<br>`lib/Features/home/presentation/screens/home_screen.dart:1,38,45-46` | Low — lint warnings and noisy debug logs. |

---

## 2. API Layer & Error Handling

### Evidence (`lib/core/services/weather_api.dart`, `lib/core/constants/api_constants.dart`, platform manifests)

1. **Cleartext HTTP (`http://`)** (`lib/core/constants/api_constants.dart:2`):
   - `baseUrl` is `'http://api.weatherapi.com/v1'` instead of `'https://api.weatherapi.com/v1'`.
   - Android 9+ blocks cleartext traffic by default (`android/app/src/main/AndroidManifest.xml` defines no cleartext config), iOS App Transport Security (ATS) blocks non-HTTPS connections (`ios/Runner/Info.plist` has no ATS exception), and HTTPS web deployments block mixed-content HTTP requests.
2. **Unencoded query string interpolation** (`lib/core/services/weather_api.dart:13,26`):
   - Requests build `'$baseUrl/$forecast?key=$apiKey&q=$city&days=$days&aqi=no&alerts=no'` and `'$baseUrl/$autoCompleteUrl?key=$apiKey&q=$query'` directly instead of using Dio's `queryParameters`.
   - Spaces, non-ASCII characters, `#`, or `&` inside user input are not URL-encoded and can pollute or inject extra query parameters (reproduced in `test/services/weather_api_test.dart`).
3. **Lossy & potentially leaky error handling** (`lib/core/services/weather_api.dart:16-20,31-35`):
   - `on DioException catch (e) { throw Exception(e.message); }` discards `e.type`, `e.response?.statusCode`, and WeatherAPI's structured error body (`e.response?.data['error']['message']`).
   - In Dio 5.x, `e.message` is nullable (`String?`) and for certain exceptions includes full request URI diagnostics; because `WeatherCubit` stores `e.toString()` in `WeatherError` (`weather_cubit.dart:38,49`) and `HomeScreen` renders `state.message` verbatim (`home_screen.dart:53`), raw technical strings — and potentially request URLs containing query parameters — can surface directly in the UI.
   - Generic `catch (e) { throw Exception(e.toString()); }` double-wraps exceptions and strips original stack traces.
4. **No timeouts or cancellation** (`lib/core/services/weather_api.dart:6-37`, `lib/core/logic/weather_cubit.dart:27,44`):
   - `Dio()` uses default unlimited/long timeouts (no `BaseOptions(connectTimeout: ..., receiveTimeout: ...)`), and methods accept no `CancelToken`.
5. **Implicit dynamic casts & inconsistent return types** (`lib/core/services/weather_api.dart:10-36`):
   - `getWeather` returns `response.data` directly as `Future<Map<String, dynamic>>` (raw JSON), while `autoCompleteSearch` parses `response.data` into `List<Suggestions>`. Non-JSON or unexpected payload shapes trigger `TypeError` caught and rewrapped as generic `Exception`.
6. **Missing platform network permissions/entitlements**:
   - `android/app/src/main/AndroidManifest.xml` does **not** declare `<uses-permission android:name="android.permission.INTERNET" />` (it only exists in `android/app/src/debug/AndroidManifest.xml:6`), which causes all network requests to fail in Android release builds.
   - `macos/Runner/DebugProfile.entitlements` and `macos/Runner/Release.entitlements` both set `com.apple.security.app-sandbox = true` without `com.apple.security.network.client`, blocking outbound network calls on macOS.
   - `android/app/build.gradle:24,37` still uses placeholder `applicationId = "com.example.weather_app"` and signs release builds with `signingConfigs.debug`.
7. **Plan-limit mismatch**: `WeatherCubit.getWeather` defaults to `days = 14` (`weather_cubit.dart:23`), whereas WeatherAPI's free tier returns at most 3 days.

---

## 3. API-Key Handling (Generic Assessment — No Secrets Printed)

- **Current implementation**: `lib/core/constants/api_constants.dart:1` defines `const String apiKey = '';` in a git-tracked source file, and `lib/core/services/weather_api.dart:13,26` interpolates that constant directly into a plaintext `http://` query string (`?key=...`).
- **Observed facts**:
  - On the current branch, `apiKey` is an empty string (no live credential is checked into the current working tree).
  - There is no startup or pre-request guard checking `apiKey.isEmpty`, so running the app without local edits sends requests with an empty `key=` parameter and fails with an opaque API error.
  - Because `api_constants.dart` is tracked by git, developers configuring a local key risk committing their credential into repository history (where it remains accessible even if later cleared).
  - Sending the key over plaintext `http://` exposes it in transit to network intermediaries and proxy logs.
  - Rendering raw `DioException` text in `HomeScreen` (`home_screen.dart:53`) risks echoing request URLs containing the key query parameter on screen or in crash logs.
  - Any API key embedded in a client mobile/web binary can be extracted by reverse engineering; for public production apps, client-side secrets should be treated as non-confidential or moved behind a backend proxy.

---

## 4. Model Parsing Robustness

All 9 model classes (`lib/Features/home/models/*.dart`, `lib/Features/search/models/*.dart`) were inspected and tested with fixture payloads (`test/models/weather_models_test.dart`):

| Model File | Findings & Risks |
| :--- | :--- |
| `lib/Features/home/models/day.dart` | **Reproduced runtime bug**: `maxTemp`, `minTemp`, `avgTemp`, `maxWind` are typed `double` (`lines 4-7`) and assigned directly from `json[...]` (`lines 22-25`) without `.toDouble()`. JSON whole numbers (e.g., `20` or `0`) decode as `int` in Dart and throw `TypeError`. Also: `maxWind`, `willItRain`, `condition` are non-`final`; `willItRain` actually parses `daily_chance_of_rain` (0–100%), not `daily_will_it_rain`; `maxWind` is never displayed in UI. |
| `lib/Features/search/models/suggestions.dart` | **Reproduced runtime bug**: `lat` and `lon` are typed `final double` (`lines 5-6`) and assigned directly from `json['lat']` / `json['lon']` (`lines 23-24`) without `.toDouble()`, throwing `TypeError` on integer coordinates (e.g., `0`). Also: no null fallbacks on `name`/`region`/`country`/`url`; `region`/`lat`/`lon`/`url` are unused in UI; plural class name represents one item. |
| `lib/Features/home/models/weather_model.dart` | Direct `json['location']` and `json['forecast']` indexing (`lines 15-16`) throws `TypeError` on API error envelopes (`{"error": {...}}`) or missing keys. Ignores WeatherAPI's `current` object, so the home screen displays today's daily `avgTemp` rather than current real-time temperature. |
| `lib/Features/home/models/forecast.dart` | `List<Days> days` is non-`final` (`line 4`). Iterating `json['forecastday']` (`line 12`) throws `TypeError` if `forecastday` is null or missing. |
| `lib/Features/home/models/days.dart` | Plural class name `Days` represents a single day; direct non-null casts on `date`, `day`, `astro` (`lines 17-19`). |
| `lib/Features/home/models/location.dart` | Direct non-null casts on `name`, `country`, `region` (`lines 14-16`). If `region` is null (some small territories return empty/null regions), parsing fails even though `region` is never rendered. |
| `lib/Features/home/models/condition.dart` | Direct non-null casts on `text`, `icon` (`lines 12-13`). Downstream widgets unconditionally prepend `'https:'` (`show_data.dart:41`, `forecast_days.dart:43`), which would break if the API ever returns an absolute `https://` URL. |
| `lib/Features/home/models/astro.dart` | Direct non-null casts on all 5 fields (`lines 18-22`). Unused fields (`moonrise`, `moonset`, `moon_phase`) can fail the entire forecast parse if null/omitted. |
| `lib/Features/search/models/auto_complete.dart` | `List<Suggestions> suggestions` is non-`final` (`line 4`). Accepts untyped `List json` (`line 8`) and assumes each element is `Map<String, dynamic>`. |

Additionally, **no model class implements `toJson()`, `==`, `hashCode`, or `toString()`**, and there is **no standalone unit-conversion or formatting utility** (temperature strings like `'${...}° C'` are interpolated inline across `show_data.dart`, `today_status.dart`, and `forecast_days.dart`).

---

## 5. UI/UX & Accessibility

### Verified Runtime Crashes & Layout Overflows

1. **Unchecked `forecast.days[0]` indexing (`RangeError`)**:
   - `lib/Features/home/presentation/widgets/show_data.dart:41,43,50`
   - `lib/Features/home/presentation/widgets/today_status.dart:27,36,45`
   - `lib/Features/home/presentation/widgets/sun_rise_box.dart:27`
   - `lib/Features/home/presentation/widgets/sun_set_box.dart:27`
   - Reproduced in `test/presentation/formatting_and_widgets_test.dart` (`TodayStatus throws RangeError when forecast.days is empty`).
2. **Vertical `RenderFlex` overflow in `ForecastDays` on wider/landscape viewports**:
   - `lib/Features/home/presentation/widgets/forecast_days.dart:16-67` puts a `Column` (date + unsized `Image.network` + `SizedBox(height: 10.h)` + 3 temperature lines) inside `SizedBox(height: 150.h)` and `MyContainer(height: 0, width: 100)`.
   - On an `800×600` viewport (tablet/web/landscape; note `ios/Runner/Info.plist:31-43` enables landscape orientations), `ScreenUtilInit(minTextAdapt: true)` scales text larger than `150.h` can fit, causing a **114–115 px bottom `RenderFlex` overflow** (reproduced in `test/presentation/formatting_and_widgets_test.dart`).
3. **Horizontal `RenderFlex` overflow in `TodayStatus` under text scaling**:
   - `lib/Features/home/presentation/widgets/today_status.dart:19-51` places 6 unconstrained children (3× 32×32 PNGs + 3 `16.sp` texts) in a `Row`. On the `360×690` design size with `1.3×` text scaling (or wide glyphs/negative double-digit temperatures), the `Row` overflows horizontally on the right (reproduced in `test/presentation/formatting_and_widgets_test.dart`).

### Additional UI/UX Findings

- **Confusing `MyContainer(height: 0)` hack** (`lib/Features/home/presentation/widgets/forecast_days.dart:27`): Passes `height: 0` and relies on horizontal `ListView` tight cross-axis constraints overriding it.
- **Misleading search bar affordances** (`lib/Features/search/presentation/widgets/country_search_bar.dart:22-28`):
  - `hintText: 'Search for a country'` contradicts city-level search behavior.
  - The leading `Icons.search_rounded` button calls `Navigator.of(context).pop()` instead of triggering a search.
- **Incorrect parameter/label wiring**:
  - `ShowData` passes `region: location.country` to `TitleBoxWidget` (`show_data.dart:33-36`), ignoring `location.region`.
  - `TitleBoxWidget` formats `'$city ,'` with a stray space before the comma (e.g., `'Cairo , Egypt'`) and hardcodes `'Today'` (`title_box_widget.dart:22,41`).
  - `SuggestionsBox` displays only `name` and `country` (omitting `region`), making same-country cities with identical names indistinguishable, and wraps `Expanded` inside `Visibility` (`suggestions_box.dart:14-16`), which is fragile if `SuggestionsBox` is ever moved out of a `Flex` or `maintainState` is enabled.
- **Image handling issues**:
  - `Image.network` in `show_data.dart:37-41` (`fit: BoxFit.fill` with independent `100.w`/`100.h` scaling distorts aspect ratio) and `forecast_days.dart:42-43` (unsized) both omit `errorBuilder` and `loadingBuilder`.
  - `assets/sunrise.png` (`225×221`, 49 KB) and `assets/sunset.png` (`161×166`, 27 KB) are rendered without explicit `width`/`height` in `sun_rise_box.dart:25` and `sun_set_box.dart:25`, producing inconsistent visual proportions.
- **Missing UX capabilities**: No Retry action on `HomeScreen` error view (`home_screen.dart:51-54`), no pull-to-refresh, no loading/error/empty-results state in `SearchScreen`, no °C/°F unit toggle or temperature rounding, and hardcoded single blue background (`Color(0xff4EA3DB)`) across both screens.

### Accessibility (WCAG) Findings

- **Low color contrast**:
  - White (`#FFFFFF`) text on `#4EA3DB` has a contrast ratio of **~2.9:1**, failing WCAG AA (4.5:1 for normal text; 3.0:1 for large text).
  - White text inside `MyContainer` (`Color.fromRGBO(255, 255, 255, 0.24)` blended over `#4EA3DB` ≈ `#78B9E4`) drops to **~2.1:1** (`my_container.dart:19`).
  - `SuggestionsBox` subtitle (`suggestions_box.dart:23-26`) and `HomeScreen` error/fallback text (`home_screen.dart:53,61`) rely on default dark theme text on `#4EA3DB`, and `SearchScreen`'s `AppBar` back arrow inherits dark color on `#4EA3DB`.
- **Small, thin typography**: `ForecastDays` uses `10.sp` with `FontWeight.w300` (`forecast_days.dart:40,50,57,64`), reducing legibility.
- **Missing screen-reader labels & tooltips**:
  - `HomeScreen` search `IconButton` (`home_screen.dart:28-31`) and `CountrySearchBar` leading/trailing `IconButton`s (`country_search_bar.dart:15-28`) lack `tooltip`.
  - All `Image.asset` and `Image.network` icons lack `semanticLabel` / `excludeFromSemantics`, so TalkBack/VoiceOver reads bare values (`"10%"`, `"16.2° C"`, `"28.5° C"`, `"05:50 AM"`, `"06:40 PM"`) with no spoken context (rain chance, min/max temp, sunrise/sunset).
- **Broken OS text scaling**: `TitleBoxWidget` uses `RichText` (`title_box_widget.dart:20`) instead of `Text.rich`, which ignores ambient `MediaQuery.textScaler`; fixed container heights (`70.h`, `100.h`, `150.h`) clip or overflow when system text scale increases.

---

## 6. Performance

1. **Per-request `Dio` creation** (`lib/core/logic/weather_cubit.dart:27,44`): Instantiating `WeatherApi(dio: Dio())` on every request prevents HTTP keep-alive connection pooling and repeats client setup overhead.
2. **Unthrottled autocomplete network calls** (`lib/Features/search/presentation/widgets/country_search_bar.dart:30-32`): Fires one HTTP request per keystroke with no debounce, minimum query length, or `CancelToken`.
3. **Eager layout from `shrinkWrap: true`** (`lib/Features/home/presentation/widgets/forecast_days.dart:21`): `ListView.builder` already sits inside a bounded `SizedBox(height: 150.h, width: double.infinity)`, so `shrinkWrap: true` needlessly defeats lazy viewport child building.
4. **Over-broad `BlocBuilder` & missing `const` in `SearchScreen`** (`lib/Features/search/presentation/screens/search_screen.dart:26-38`): Wraps `CountrySearchBar()` and `SuggestionsBox()` (both missing `const`) inside `BlocBuilder` with no `buildWhen`, rebuilding the search bar on every state emission.
5. **Repeated `context.read<WeatherCubit>()` calls in list items** (`lib/Features/search/presentation/widgets/suggestions_box.dart:18-31`): Calls `context.read<WeatherCubit>()` repeatedly per rendered `ListTile` instead of reading from `BlocBuilder` state once.
6. **Uncached network images & full-resolution asset decoding**: `Image.network` (`show_data.dart:37`, `forecast_days.dart:42`) has no disk cache or `cacheWidth`/`cacheHeight`, and `assets/sunrise.png` (225×221, 49 KB) / `assets/sunset.png` (161×166, 27 KB) decode at full size without explicit target dimensions.
7. **Unused dependencies** (`pubspec.yaml:36,40`): `blurrycontainer: ^2.1.0` and `cupertino_icons: ^1.0.8` are listed in `dependencies` but never imported in `lib/`.

---

## 7. Prioritized Fixes *(Suggestions Only — Not Implemented Here)*

### P0 — Critical (Security, Transport & Crash Prevention)
- **Suggestion P0.1 — Switch to HTTPS & externalize API key**: Change `baseUrl` (`lib/core/constants/api_constants.dart:2`) to `https://api.weatherapi.com/v1`, read the key via `const String.fromEnvironment('WEATHER_API_KEY')` (with an untracked `--dart-define-from-file` config and `.gitignore` entry), fail fast with a user-friendly message if empty, and avoid logging/rendering raw request URLs. For public production releases, proxy requests through a backend service.
- **Suggestion P0.2 — URL-encode queries via Dio `queryParameters`**: Refactor `WeatherApi.getWeather` and `WeatherApi.autoCompleteSearch` (`lib/core/services/weather_api.dart:12-14,25-27`) to pass `key`, `q`, `days`, `aqi`, and `alerts` via `dio.get('/$forecast', queryParameters: {...})`.
- **Suggestion P0.3 — Add missing platform network permissions**: Add `<uses-permission android:name="android.permission.INTERNET" />` to `android/app/src/main/AndroidManifest.xml`, and add `<key>com.apple.security.network.client</key><true/>` to `macos/Runner/{DebugProfile,Release}.entitlements`.
- **Suggestion P0.4 — Fix `int`-to-`double` JSON parsing crashes**: Parse all floating-point fields via `(json[...] as num?)?.toDouble() ?? 0.0` (or explicit schema validation) in `lib/Features/home/models/day.dart:22-25` and `lib/Features/search/models/suggestions.dart:23-24`, and add null-safe guards across all `fromJson` factories.
- **Suggestion P0.5 — Guard empty `forecast.days`**: Check `forecast.days.isEmpty` in `ShowData` (and child widgets `TodayStatus`, `SunRiseBox`, `SunSetBox`) before indexing `forecast.days[0]`, displaying a clean empty state instead of throwing `RangeError`.

### P1 — High (Correctness & Core UX)
- **Suggestion P1.1 — Decouple forecast state from search autocomplete state**: Move autocomplete into a dedicated `SearchCubit` (or hold `weather` and `suggestions` as independent fields on one immutable state class) so typing in `SearchScreen` and pressing Back never wipes `HomeScreen` to `'No data found'`.
- **Suggestion P1.2 — Inject `WeatherApi` with shared `Dio` & fix Cubit lifecycle**: Pass `WeatherApi` (with configured `connectTimeout`/`receiveTimeout` on a shared `Dio`) into `WeatherCubit`'s constructor, trigger initial loading via `BlocProvider(create: (_) => WeatherCubit(api)..getWeather())` instead of inside `HomeScreen.build()`, move `SearchController` to a `StatefulWidget` (or dispose it in `WeatherCubit.close()`), guard `emit()` with `if (!isClosed)`, and pass `city` explicitly into `getWeather(city)`.
- **Suggestion P1.3 — Fix `ForecastDays` and `TodayStatus` layout overflows**: Replace fixed `SizedBox(height: 150.h)` / `MyContainer(height: 0)` in `forecast_days.dart` with explicit icon sizing (`48×48`), `Flexible`/`FittedBox` or adaptive card heights, and wrap `TodayStatus`'s icon+text pairs in `Flexible`/`Wrap` so both widgets survive landscape/tablet viewports and `1.3×–2.0×` system text scaling.
- **Suggestion P1.4 — Structured error handling & Retry UX**: Map `DioExceptionType` and WeatherAPI's `error.message` into user-friendly messages (offline, invalid key, city not found, timeout), and add a Retry button and `RefreshIndicator` on `HomeScreen`.
- **Suggestion P1.5 — Fix search UX & debounce**: Debounce `onChanged` (e.g., 300–400 ms) with `CancelToken`, do not query when input is empty (especially on Clear), change `hintText` to `'Search for a city'`, make the leading icon either a back arrow or a submit action, and display `region` alongside `name`/`country`.

### P2 — Medium (Accessibility, Performance & Code Quality)
- **Suggestion P2.1 — Meet WCAG AA contrast & screen-reader support**: Darken the primary background/card surfaces (e.g., navy `#21384A` / steel blue `#396685`) to achieve ≥ 4.5:1 contrast with white text, replace `RichText` in `TitleBoxWidget` with `Text.rich`, increase `ForecastDays` font sizes to ≥ `12.sp`, and add `tooltip` / `semanticLabel` / `Semantics` labels on all icon buttons and weather/astronomy metrics.
- **Suggestion P2.2 — Performance & widget polish**: Remove `shrinkWrap: true` in `forecast_days.dart:21`, scope `SearchScreen`'s `BlocBuilder` around `SuggestionsBox` only with `const` widgets, add `errorBuilder`/`loadingBuilder` and `BoxFit.contain` to `Image.network`, normalize icon URLs (`icon.startsWith('http') ? icon : 'https:$icon'`), and size `sunrise.png`/`sunset.png` explicitly.
- **Suggestion P2.3 — Extract formatting & optional unit conversion**: Introduce a dedicated weather formatting helper (e.g., temperature rounding, °C/°F conversion, date formatting, `'City, Country'` without stray comma space) and parse WeatherAPI's `current` object for live temperature display.
- **Suggestion P2.4 — Clean up analyzer warnings**: Replace `package:bloc/bloc.dart` and `package:meta/meta.dart` in `weather_cubit.dart` with `package:flutter_bloc/flutter_bloc.dart` and `package:flutter/foundation.dart`.

### P3 — Low (Repository Hygiene)
- **Suggestion P3.1 — Remove dead code & unused dependencies**: Remove unused `blurrycontainer` and `cupertino_icons` from `pubspec.yaml`, remove or implement `Routes.splashScreen`, delete commented-out code in `app_router.dart`, remove production `log()` calls, rename `Days` -> `ForecastDay` / `Suggestions` -> `LocationSuggestion`, standardize `lib/core/routes/` and `lib/features/` to lowercase, replace placeholder Android `applicationId`/release signing config before publishing, and add a `LICENSE` file if distributing under an open-source license.

---

## 8. Automated Test Suite & Verification Results

An offline test suite (no live network calls, no real API keys, zero edits to `lib/` or `pubspec.yaml`) was added in this branch:

| Test File | Coverage |
| :--- | :--- |
| `test/fixtures/weather_fixtures.dart` | Deterministic WeatherAPI `forecast.json` & `search.json` fixtures, sample model builders, 1×1 PNG bytes, and `FakeHttpOverrides` |
| `test/models/weather_models_test.dart` | Unit tests for all 9 models (`Condition`, `Astro`, `Day`, `Days`, `Location`, `Forecast`, `WeatherModel`, `Suggestions`, `AutoComplete`), including characterization tests for the `int`-to-`double` `TypeError` bugs |
| `test/services/weather_api_test.dart` | Offline `WeatherApi` tests via fake Dio `HttpClientAdapter` (request construction, unencoded query-parameter characterization, HTTP 400/403/timeout/non-Map errors) |
| `test/logic/weather_cubit_test.dart` | Offline `WeatherCubit` state transitions via `FakeHttpOverrides` (`WeatherInitial` -> `WeatherLoading` -> `WeatherLoaded`/`WeatherError`, `AutoCompleteLoaded`, default queries `'london'`/`'New York'`, state-clobbering bug) |
| `test/presentation/formatting_and_widgets_test.dart` | Widget & formatting tests (`TitleBoxWidget`, `TodayStatus`, `SunRiseBox`, `SunSetBox`, `ForecastDays`, `ShowData`, `AppRouter`), plus characterization tests reproducing `ForecastDays` 800×600 overflow, `TodayStatus` 1.3× text-scale overflow, and empty-forecast `RangeError` |
| `test/widget_test.dart` | Replaces the failing default Flutter counter template test with offline `HomeScreen`, `SearchScreen`, navigation, search/clear interactions, and `MyApp` boot smoke tests |

**Executed command** (Flutter 3.50.0 / Dart 3.14.0):

```bash
flutter test --reporter expanded
```

**Result**: **54 tests passed, 0 failed** (`All tests passed!`).

*(Baseline note: prior to replacing `test/widget_test.dart`, the existing default counter test failed at `test/widget_test.dart:22` because `MyApp` does not render `'0'`.)*

---

## 9. File-by-File Evidence Index

| File | Key Factual Observations |
| :--- | :--- |
| `lib/main.dart` | `ScreenUtilInit(360×690)` wrapping `BlocProvider<WeatherCubit>` and `MaterialApp`; no `ThemeData`. |
| `lib/core/constants/api_constants.dart` | Empty `apiKey` in tracked source; plaintext `http://api.weatherapi.com/v1` `baseUrl`. |
| `lib/core/services/weather_api.dart` | Accepts injected `Dio`; raw string-interpolated URLs; lossy `DioException` wrapping (`e.message`); inconsistent return types. |
| `lib/core/logic/weather_cubit.dart` | Inline `WeatherApi(dio: Dio())`; undisposed `SearchController`; shared forecast/search state; no `isClosed` guard; transitive `bloc`/`meta` imports; `log()` left in code. |
| `lib/core/logic/weather_state.dart` | 5 `@immutable` state classes; no `==`/`hashCode` overrides. |
| `lib/core/Routes/routes.dart` | PascalCase directory; unused `Routes.splashScreen`. |
| `lib/core/Routes/app_router.dart` | Handles `/` and `/search_screen` + fallback; commented-out dead code (`lines 7,14-15`). |
| `lib/core/extensions/navigation.dart` | `navigateTo` returns `void`; `navigateToAndRemoveUntil` and `navigateToAndReplace` unused. |
| `lib/Features/home/models/weather_model.dart` | Unchecked `json['location']`/`json['forecast']`; ignores `current` object. |
| `lib/Features/home/models/location.dart` | Unchecked casts; `region` unused in UI. |
| `lib/Features/home/models/forecast.dart` | Mutable `days` list; unchecked `json['forecastday']` iteration. |
| `lib/Features/home/models/days.dart` | Plural class name for single day; unchecked nested casts. |
| `lib/Features/home/models/day.dart` | `int` JSON values crash `double` fields (`TypeError`); `willItRain` parses `daily_chance_of_rain`; `maxWind` unused; non-`final` fields. |
| `lib/Features/home/models/condition.dart` | Unchecked casts; relies on protocol-relative `icon`. |
| `lib/Features/home/models/astro.dart` | Unchecked casts on 5 fields, 3 of which (`moonrise`, `moonset`, `moonPhase`) are unused. |
| `lib/Features/search/models/auto_complete.dart` | Mutable `suggestions` list; accepts raw `List`. |
| `lib/Features/search/models/suggestions.dart` | `int` JSON values crash `double` `lat`/`lon` (`TypeError`); 4 of 6 fields unused; plural class name. |
| `lib/Features/home/presentation/screens/home_screen.dart` | Calls `getWeather()` in `build()`; `AutoCompleteLoaded` falls through to `'No data found'`; no Retry; no tooltip on search `IconButton`. |
| `lib/Features/home/presentation/widgets/show_data.dart` | Unchecked `forecast.days[0]`; passes `location.country` as `region`; `Image.network` uses `BoxFit.fill` with no `errorBuilder`. |
| `lib/Features/home/presentation/widgets/title_box_widget.dart` | `RichText` ignores `textScaler`; stray space before comma (`'$city ,'`); hardcoded `'Today'`. |
| `lib/Features/home/presentation/widgets/today_status.dart` | Unchecked `forecast.days[0]`; unconstrained `Row` overflows horizontally under `1.3×` text scaling; no semantic labels. |
| `lib/Features/home/presentation/widgets/sun_rise_box.dart` | Unchecked `forecast.days[0]`; unsized 225×221 `sunrise.png`; no semantic label. |
| `lib/Features/home/presentation/widgets/sun_set_box.dart` | Unchecked `forecast.days[0]`; unsized 161×166 `sunset.png`; no semantic label. |
| `lib/Features/home/presentation/widgets/forecast_days.dart` | `shrinkWrap: true` in bounded `ListView`; `height: 0` hack; `10.sp` thin text; vertical `RenderFlex` overflow on `800×600`; unsized `Image.network` with no `errorBuilder`. |
| `lib/Features/home/presentation/widgets/my_container.dart` | Translucent white (`0.24` alpha) over `#4EA3DB` yields ~2.1:1 contrast for white text. |
| `lib/Features/search/presentation/screens/search_screen.dart` | `BlocBuilder` ignores `state`, rebuilds `CountrySearchBar`, omits `const`; dark default back icon on blue. |
| `lib/Features/search/presentation/widgets/country_search_bar.dart` | Unthrottled `onChanged`; clear triggers `'New York'` lookup; leading search icon calls `pop()`; `'Search for a country'` hint; no tooltips. |
| `lib/Features/search/presentation/widgets/suggestions_box.dart` | `Visibility` wrapping `Expanded`; reads `cubit.suggestions` directly instead of state; low-contrast default subtitle color; omits `region`. |
| `pubspec.yaml`, `android/`, `ios/`, `macos/` | Unused `blurrycontainer` & `cupertino_icons`; missing Android `INTERNET` permission in main manifest; missing macOS `network.client` entitlement; debug release signing & placeholder `applicationId`. |
