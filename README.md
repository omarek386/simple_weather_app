<div align="center">

![Simple Weather App Header](https://capsule-render.vercel.app/api?type=waving&color=0:21384A,50:396685,100:79ADAD&height=220&section=header&text=Simple%20Weather%20App&fontSize=44&fontColor=F0F6FC&fontAlignY=38&desc=Flutter%20Weather%20%26%20Forecast%20Client%20%E2%80%A2%20Cubit%20%E2%80%A2%20Dio%20%E2%80%A2%20WeatherAPI&descAlignY=58&descSize=16&animation=fadeIn)

<p>
  <img src="https://img.shields.io/badge/Flutter-Multi--Platform-396685?style=for-the-badge&logo=flutter&logoColor=79ADAD&labelColor=21384A" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-%5E3.6.1-396685?style=for-the-badge&logo=dart&logoColor=79ADAD&labelColor=21384A" alt="Dart SDK ^3.6.1" />
  <img src="https://img.shields.io/badge/State-flutter__bloc%20%5E9.0.0-79ADAD?style=for-the-badge&labelColor=21384A" alt="flutter_bloc ^9.0.0" />
  <img src="https://img.shields.io/badge/HTTP-Dio%20%5E5.7.0-396685?style=for-the-badge&labelColor=21384A" alt="Dio ^5.7.0" />
  <img src="https://img.shields.io/badge/UI-flutter__screenutil%20%5E5.9.3-79ADAD?style=for-the-badge&labelColor=21384A" alt="flutter_screenutil ^5.9.3" />
  <img src="https://img.shields.io/badge/Data-WeatherAPI.com-21384A?style=for-the-badge&labelColor=396685" alt="WeatherAPI.com" />
</p>

</div>

---

## Overview

**Simple Weather App** (`weather_app`) is a Flutter weather client that fetches daily forecast data and live location autocomplete suggestions from [WeatherAPI.com](https://www.weatherapi.com/). Built with `flutter_bloc` (`Cubit`), `dio`, and `flutter_screenutil`, the app follows a feature-oriented layout with centralized named routing and modular presentation widgets.

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center">
        <img src="https://github.com/user-attachments/assets/f5610178-343d-4f84-af40-2440fb625904" alt="Home Screen" width="280" />
        <br />
        <sub><b>Home Screen</b></sub>
      </td>
      <td align="center">
        <img src="https://github.com/user-attachments/assets/82d78664-4334-443a-adf8-91e3d6269def" alt="Forecast Screen" width="280" />
        <br />
        <sub><b>Forecast View</b></sub>
      </td>
    </tr>
  </table>
</div>

---

## Features

Verified directly from the source code under `lib/`:

- **Initial Weather Fetch**: Automatically loads a forecast for `london` on startup (`WeatherInitial` state) via WeatherAPI's `forecast.json` endpoint (`days = 14`, subject to API plan limits).
- **Daily Weather Summary (`HomeScreen`)**:
  - Displays the selected city name, country, weather condition icon, average temperature (`° C`), and condition description.
  - Shows a status card (`TodayStatus`) with today's rain chance (`%`), minimum temperature (`° C`), and maximum temperature (`° C`) alongside bundled PNG icons.
- **Astronomy Details**: Renders today's **sunrise** (`SunRiseBox`) and **sunset** (`SunSetBox`) times using bundled assets (`assets/sunrise.png`, `assets/sunset.png`).
- **Multi-Day Forecast Strip (`ForecastDays`)**: Horizontal `ListView.builder` displaying each returned forecast day's date, condition icon, and average / max / min temperatures (`° C`).
- **City Search with Live Autocomplete (`SearchScreen`)**:
  - Queries WeatherAPI's `search.json` endpoint as the user types in `CountrySearchBar`.
  - Renders matching locations (`name` and `country`) in `SuggestionsBox`; tapping a suggestion or submitting the search input fetches weather for that city and navigates back to `HomeScreen`.
- **State & Navigation Management**:
  - Reactive UI states (`WeatherInitial`, `WeatherLoading`, `WeatherLoaded`, `WeatherError`, `AutoCompleteLoaded`) managed by `WeatherCubit`.
  - Named routing via `AppRouter` (`/` for `HomeScreen`, `/search_screen` for `SearchScreen`) with a `BuildContext` `Navigation` extension and an unknown-route fallback view.
- **Responsive UI Scaling**: Configured with `ScreenUtilInit` (`designSize: Size(360, 690)`, `minTextAdapt: true`, `splitScreenMode: true`).

---

## Tech Stack

| Layer | Technology | Version / Details |
| :--- | :--- | :--- |
| **Framework** | Flutter | Multi-platform template (`android`, `ios`, `web`, `linux`, `macos`, `windows`) |
| **Language** | Dart | `sdk: ^3.6.1` |
| **State Management** | `flutter_bloc` | `^9.0.0` (`Cubit<WeatherState>`, `BlocProvider`, `BlocBuilder`) |
| **Networking** | `dio` | `^5.7.0` (`WeatherApi` REST client) |
| **Responsive Layout** | `flutter_screenutil` | `^5.9.3` |
| **Weather Data API** | WeatherAPI.com | `forecast.json` & `search.json` (`/v1`) |
| **Linting** | `flutter_lints` | `^5.0.0` (`analysis_options.yaml`) |

> [!NOTE]
> `pubspec.yaml` also lists `cupertino_icons: ^1.0.8` and `blurrycontainer: ^2.1.0`; neither is currently imported in `lib/`.

---

## Architecture & Project Structure

### Screens & Routes

| Route Constant | Path | Screen | Responsibility |
| :--- | :--- | :--- | :--- |
| `Routes.homeScreen` | `/` | `HomeScreen` | Displays current day summary, sunrise/sunset cards, multi-day forecast list, and search action. |
| `Routes.searchScreen` | `/search_screen` | `SearchScreen` | Provides live city autocomplete search and triggers forecast fetches on selection or submit. |

### Directory Tree

```text
simple_weather_app/
├── assets/
│   ├── Type=cloud-rain-light.png
│   ├── Type=sun-dim-light.png
│   ├── Type=thermometer-simple-light.png
│   ├── sunrise.png
│   └── sunset.png
├── lib/
│   ├── main.dart                                 # App entry point, ScreenUtilInit & BlocProvider setup
│   ├── core/
│   │   ├── Routes/
│   │   │   ├── app_router.dart                   # Route generator (HomeScreen, SearchScreen, fallback)
│   │   │   └── routes.dart                       # Route path constants
│   │   ├── constants/
│   │   │   └── api_constants.dart                # WeatherAPI baseUrl, endpoint paths, apiKey placeholder
│   │   ├── extensions/
│   │   │   └── navigation.dart                   # BuildContext navigation helpers
│   │   ├── logic/
│   │   │   ├── weather_cubit.dart                # WeatherCubit (getWeather, searchAutoComplete)
│   │   │   └── weather_state.dart                # WeatherState subclasses
│   │   └── services/
│   │       └── weather_api.dart                  # Dio HTTP client for forecast & search endpoints
│   └── Features/
│       ├── home/
│       │   ├── models/                           # WeatherModel, Location, Forecast, Days, Day, Condition, Astro
│       │   └── presentation/
│       │       ├── screens/home_screen.dart
│       │       └── widgets/                      # ShowData, TitleBoxWidget, TodayStatus, SunRiseBox,
│       │                                         # SunSetBox, ForecastDays, MyContainer
│       └── search/
│           ├── models/                           # AutoComplete, Suggestions
│           └── presentation/
│               ├── screens/search_screen.dart
│               └── widgets/                      # CountrySearchBar, SuggestionsBox
├── docs/
│   └── deep-review.md                            # File-by-file architecture, security, UX & performance audit
├── test/
│   ├── fixtures/weather_fixtures.dart            # Offline WeatherAPI JSON fixtures & fake HTTP overrides
│   ├── logic/weather_cubit_test.dart             # WeatherCubit state transition tests
│   ├── models/weather_models_test.dart           # Model JSON parsing & edge-case tests
│   ├── presentation/formatting_and_widgets_test.dart  # Formatting, widget & AppRouter tests
│   ├── services/weather_api_test.dart            # WeatherApi tests with fake Dio adapter
│   └── widget_test.dart                          # Offline HomeScreen, SearchScreen & MyApp smoke tests
├── analysis_options.yaml
└── pubspec.yaml
```

### Data Flow

```text
WeatherAPI.com (forecast.json / search.json)
        │
        ▼
  WeatherApi (Dio)
        │
        ▼
  WeatherCubit (Bloc / Cubit)
        │  emits WeatherLoading | WeatherLoaded | AutoCompleteLoaded | WeatherError
        ▼
  HomeScreen & SearchScreen (BlocBuilder)
```

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart `^3.6.1`
- A free API key from [WeatherAPI.com](https://www.weatherapi.com/)
- An emulator, simulator, desktop target, or physical device configured for Flutter

### Setup & Run

1. **Clone the repository**

   ```bash
   git clone https://github.com/omarek386/simple_weather_app.git
   cd simple_weather_app
   ```

2. **Install dependencies**

   ```bash
   flutter pub get
   ```

3. **Configure your WeatherAPI key**

   Open `lib/core/constants/api_constants.dart` and set `apiKey` to your own WeatherAPI.com key locally:

   ```dart
   const String apiKey = '<YOUR_WEATHERAPI_KEY>';
   ```

   > [!WARNING]
   > Do not commit your personal API key to version control. Keep `apiKey` empty in tracked commits or switch to `--dart-define` (see [Code Review Notes](#code-review-notes) and [`docs/deep-review.md`](docs/deep-review.md)).

4. **Run the app**

   ```bash
   flutter run
   ```

5. **Run unit & widget tests** *(offline — no API key or live network required)*

   ```bash
   flutter test
   ```

   Tests under [`test/`](test/) cover model JSON parsing, `WeatherApi` with a fake Dio adapter, `WeatherCubit` state transitions, display formatting, routing, and screen smoke tests using deterministic local fixtures.

6. **Static analysis** *(optional)*

   ```bash
   flutter analyze
   ```

> [!NOTE]
> `lib/core/constants/api_constants.dart` currently targets `http://api.weatherapi.com/v1` (cleartext HTTP), and `android/app/src/main/AndroidManifest.xml` does not yet declare `android.permission.INTERNET` (required for Android release builds; debug builds inherit it from the debug manifest).

---

## Code Review Notes

A factual audit based strictly on inspecting the current repository snapshot (documentation & tests only — **no application code under `lib/` was modified**). For the full file-by-file review covering architecture, state management, API & error handling, API-key security, model parsing robustness, UI/UX & accessibility, performance, and prioritized suggestions, see [**`docs/deep-review.md`**](docs/deep-review.md).

### Strengths

- **Clear feature-based structure**: Separates shared infrastructure (`lib/core/`) from feature modules (`lib/Features/home/`, `lib/Features/search/`), with distinct `models/` and `presentation/` layers.
- **Explicit Cubit state hierarchy**: `WeatherCubit` uses `@immutable` state subclasses (`WeatherInitial`, `WeatherLoading`, `WeatherLoaded`, `WeatherError`, `AutoCompleteLoaded`) rather than untyped flags.
- **Modular presentation widgets**: `HomeScreen` and `SearchScreen` are decomposed into focused, readable widgets (`TitleBoxWidget`, `TodayStatus`, `SunRiseBox`, `SunSetBox`, `ForecastDays`, `MyContainer`, `CountrySearchBar`, `SuggestionsBox`).
- **Centralized routing**: `AppRouter`, `Routes`, and the `Navigation` extension keep navigation logic consistent and include a fallback route screen.
- **No committed secret on `main`**: `apiKey` in `lib/core/constants/api_constants.dart` is currently an empty string rather than a checked-in live key.

### Risks

- **API key & transport configuration (`lib/core/constants/api_constants.dart`, `lib/core/services/weather_api.dart`)**:
  - `apiKey` is stored as a compile-time constant in a git-tracked Dart file, making accidental key commits easy during local development.
  - `baseUrl` uses plain `http://` instead of `https://`, sending the API key in cleartext over the network and risking platform blocks from Android cleartext policies or iOS App Transport Security (ATS).
  - Query strings are built via manual string interpolation (`?key=$apiKey&q=$city...`) instead of Dio's `queryParameters`, so spaces or reserved characters in city names are not URL-encoded.
- **Missing Android release network permission**: `android/app/src/main/AndroidManifest.xml` omits `<uses-permission android:name="android.permission.INTERNET" />`, which will block API calls in Android release builds.
- **State management & lifecycle issues**:
  - `HomeScreen` triggers `context.read<WeatherCubit>().getWeather()` directly inside `BlocBuilder.builder` when `state is WeatherInitial` (`home_screen.dart:39`), which is a side effect inside `build()`.
  - Returning from `SearchScreen` without submitting (after typing) can leave `WeatherCubit` in `AutoCompleteLoaded`, causing `HomeScreen`'s `BlocBuilder` to hit its `else` branch and display `"No data found"`.
  - `CountrySearchBar.onChanged` invokes `searchAutoComplete()` on every keystroke without debouncing, and tapping the clear button triggers a search that falls back to `'New York'`.
  - `WeatherCubit` creates a new `WeatherApi(dio: Dio())` per request instead of reusing an injected instance, and never disposes `searchController` in an overridden `close()` method.
- **Runtime null/bounds & parsing risks**:
  - `ShowData`, `TodayStatus`, `SunRiseBox`, and `SunSetBox` index `forecast.days[0]` without verifying `forecast.days.isNotEmpty`.
  - Model `fromJson` factories cast JSON fields directly (e.g., `double` fields in `Day` and `Suggestions`), which can throw if the API returns an `int` or `null`.
  - `ForecastDays` passes `height: 0` to `MyContainer` (`forecast_days.dart:27`), relying on parent horizontal `ListView` constraints.
- **Test suite & repo hygiene**:
  - `test/widget_test.dart` is still the default Flutter counter test and does not match `MyApp`/`HomeScreen`.
  - `blurrycontainer` (`pubspec.yaml`) and `Routes.splashScreen` (`routes.dart`) are unused, directory casing mixes `Features`/`Routes` with lowercase folders, and no `LICENSE` file is present in the repository root.

### Suggested Improvements *(Suggestions Only — Not Implemented Here)*

- **Suggestion — Harden API configuration & HTTP calls**: Change `baseUrl` to `https://api.weatherapi.com/v1`, supply the key via `const String.fromEnvironment('WEATHER_API_KEY')` (using `--dart-define` or an untracked `--dart-define-from-file` JSON/env file), and pass request parameters through Dio's `queryParameters` map.
- **Suggestion — Refactor Cubit lifecycle & DI**: Inject a shared `WeatherApi` (with configured Dio timeouts) into `WeatherCubit`, trigger initial loading via `WeatherCubit(...)..getWeather()` in `BlocProvider` (or `initState`) instead of inside `build()`, and dispose `searchController` inside `WeatherCubit.close()`.
- **Suggestion — Decouple search suggestions from forecast state & add debounce**: Keep autocomplete suggestions in a dedicated `SearchCubit` (or a unified state model preserving the last loaded forecast) so navigating back from `SearchScreen` never blanks `HomeScreen`, and debounce `onChanged` requests (e.g., 300–400 ms) without querying when the input is empty.
- **Suggestion — Add defensive parsing & platform permissions**: Declare `android.permission.INTERNET` in `android/app/src/main/AndroidManifest.xml`, check `forecast.days.isNotEmpty` before indexing `days[0]`, parse numeric JSON fields via `(json[...] as num?)?.toDouble()`, and add `errorBuilder` fallbacks to `Image.network`.
- **Suggestion — Modernize tests & tidy repository metadata**: Replace `test/widget_test.dart` with unit tests for JSON models / `WeatherCubit` and widget tests using mocked `WeatherApi`, remove unused `blurrycontainer` and `Routes.splashScreen` (or implement them), standardize folder names under `lib/` to lowercase (`features/`, `routes/`), and add a `LICENSE` file if publishing under an open-source license.

---

## Author

<div align="center">

### **Omar Khalifa**
**Mobile & Full-Stack Developer** • Alexandria, Egypt

<p>
  <a href="https://omarkhalifa.me">
    <img src="https://img.shields.io/badge/Website-omarkhalifa.me-396685?style=for-the-badge&logo=googlechrome&logoColor=F0F6FC&labelColor=21384A" alt="Website" />
  </a>
  <a href="https://linkedin.omarkhalifa.me">
    <img src="https://img.shields.io/badge/LinkedIn-Omar%20Khalifa-79ADAD?style=for-the-badge&labelColor=21384A" alt="LinkedIn" />
  </a>
  <a href="mailto:omar@omarkhalifa.me">
    <img src="https://img.shields.io/badge/Email-omar%40omarkhalifa.me-396685?style=for-the-badge&logo=gmail&logoColor=F0F6FC&labelColor=21384A" alt="Email" />
  </a>
  <a href="https://github.com/omarek386">
    <img src="https://img.shields.io/badge/GitHub-omarek386-21384A?style=for-the-badge&logo=github&logoColor=79ADAD&labelColor=396685" alt="GitHub" />
  </a>
</p>

![Simple Weather App Footer](https://capsule-render.vercel.app/api?type=waving&color=0:79ADAD,50:396685,100:21384A&height=120&section=footer&text=Omar%20Khalifa%20%E2%80%A2%20Alexandria%2C%20Egypt&fontSize=15&fontColor=F0F6FC&fontAlignY=70)

</div>
