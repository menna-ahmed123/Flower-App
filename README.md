# flower_app

[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue?logo=flutter)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-%5E3.11.5-teal?logo=dart)](https://dart.dev/)

flower_app is a Flutter flower and gifting e-commerce application (branded **Flowery** in the app). Users can browse a server-driven home page, explore categories, occasions, best sellers and search results, view product details, manage a cart, check out with cash on delivery or a card payment WebView, save delivery addresses on a map, and track orders live on a map and timeline. The app also supports push notifications, profile editing, active-session management, and English/Arabic localization.

<p align="center">
  <img src="screenshots/flowery_mockup.png" alt="App mockup" width="800"/>
</p>

## Features

- **Authentication & Guest Mode** — Email/password login, registration (first/last name, email, password confirmation, phone, gender) and a three-step forgot-password flow (email request, 6-digit OTP verification with resend cooldown, new password). Guests can browse the catalog; actions that need an account open an auth bottom sheet and replay the pending action after login. Tokens are stored in `flutter_secure_storage`; `AuthInterceptors` attach the bearer token and refresh it transparently on `401` via `TokenRefreshCoordinator`, while `TokenRefreshScheduler` refreshes proactively. Logout clears the session, resets the cart and returns to login.

- **Splash** — Native splash configured with `flutter_native_splash` (`assets/images/splash.png`, background `#F9ECF0`). After startup the app opens Home when an authenticated session exists, otherwise Login.

- **Home** — Server-driven layout built from sections (`banner`, `category_rail`, `occasion_rail`, `product_rail`) rendered by `HomeViewModel`. Includes a header with the Flowery logo and a read-only search field, a delivery-address picker bottom sheet, shimmer loading, error/retry state and image-cache eviction on refresh.

- **Categories, Occasions & Best Sellers** — Category screen with tabs, a sort bottom sheet (`lowestPrice`, `highestPrice`, `newest`, `oldest`, `discount`) and a paginated product grid (page size 20). Occasion and Best Sellers screens show paginated product lists (page size 20). Pagination uses the custom `PaginationController<T>` with generation guards.

- **Search** — Debounced (500 ms) product search with submit/clear actions and paginated results (page size 20).

- **Product Details** — Image slider, price, discounted price, stock status, description and included bouquet items with quantities. “Add to cart” requires authentication and dispatches `AddCartItemEvent(productId)`. Shimmer loading and error state included.

- **Cart** — `CartViewModel` (lazy singleton) with optimistic add/remove, debounced (400 ms) quantity updates, stock clamping, rollback/retry and generation guards. Cart screen with empty/loading/error states, price-updated and pricing-unavailable banners, pull-to-refresh, checkout footer and a navigation-bar cart badge.

- **Checkout & Payment** — `CheckoutViewModel` loads the cart and checkout preview, estimates delivery when the address changes, validates gift options (recipient name/phone, card payment only) and lets the user pick a payment method (cash on delivery or credit card). `PlaceOrderUseCase` is idempotent via an idempotency key and handles `PriceChanged`, `ItemsUnavailable`, `AddressNotServiceable` and `DependencyUnavailable` (auto-retry once). Card payments open `PaymentWebView` (`webview_flutter`) and intercept the success/cancel URLs; cash on delivery goes straight to the confirmation screen, which clears the cart and offers “Track Order”.

- **Addresses & Map** — Add/edit address screen with an interactive `flutter_map` (MapTiler tiles), tap-to-select and a current-location button using `geolocator`, plus reverse geocoding (remote API first, local `geocoding` fallback), governorate/city dropdowns, recipient/phone/area/label fields and validation. Saved addresses list with edit and animated delete; the default address can be changed from the Home address sheet.

- **Orders & Live Tracking** — My Orders with Active/Completed tabs, pagination (page size 10), pull-to-refresh and load more. Order tracking (`OrderTrackingViewModel`, a `UiEventCubit`) combines 20-second polling with FCM order-change signals, and shows a status timeline, ETA section, driver card with call/WhatsApp actions, animated car, “Confirm Delivery” when awaiting confirmation, and a live map with driver/store/home markers and an OSRM route that recalculates when the driver goes off-route.

- **Push Notifications** — Firebase Messaging initialization, background handler, foreground notifications via `flutter_local_notifications`, permission requests with an “open settings” fallback, and FCM token sync (deduplicated unless forced) through the notification feature. There is no dedicated in-app notification list screen.

- **Profile & Settings** — View and edit profile (first/last name, read-only email, Egyptian phone validation, gender, avatar picking and multipart upload up to 5 MB), notification toggle, saved addresses, language bottom sheet (English/Arabic via `easy_localization`), My Orders, About Us and Terms & Conditions pages in a WebView, logout confirmation, and app version. The password row shows “Change Password”, but that flow is not implemented yet (marked TODO in code).

- **Active Sessions** — Sessions screen listing active sessions (device name, last active, location/IP, expiry) with revoke and pull-to-refresh. The `/sessions` route exists, but no UI entry point to it was found in the app.

## Tech Stack

| Area | Packages |
|---|---|
| Framework | Flutter (Dart SDK `^3.11.5`) |
| State management | `flutter_bloc`, `equatable`, `freezed_annotation` |
| Dependency injection | `get_it`, `injectable` (+ `injectable_generator`) |
| Networking | `dio`, `retrofit`, `pretty_dio_logger`, `json_annotation` |
| Local storage | `flutter_secure_storage`, `shared_preferences` |
| Routing | `go_router` |
| Code generation | `build_runner`, `retrofit_generator`, `json_serializable`, `freezed`, `injectable_generator` |
| Localization | `easy_localization` (+ generated `locale_keys.g.dart`) |
| Fonts / assets | `flutter_native_splash`, `cached_network_image`, `shimmer`, `flutter_svg`, bundled assets (`assets/images`, `assets/images/roses`, `assets/translations`, `.env`) |
| Utilities | `flutter_screenutil`, `flutter_dotenv`, `pinput`, `uuid`, `image_picker`, `permission_handler`, `url_launcher`, `webview_flutter`, `geolocator`, `geocoding`, `flutter_map`, `latlong2`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications` |
| Testing | `flutter_test`, `bloc_test`, `mockito`, `flutter_lints` |

## Architecture

The app follows a feature-first Clean Architecture layout under `lib/features/<feature>`. Most features are split into three layers (not every feature has all three — for example `payment` only has a presentation layer, and `auth` keeps shared auth pieces under `auth/core`):

- **Data** — Retrofit/Dio API clients (`AuthApiClient`, `CommerceApiClient`, `CartApiClient`, `AddressApiClient`, `OrderApiClient`, `OsrmApiClient`, `ProfileApiClient`, `SessionApiClient`, `NotificationApiClient`), DTOs generated with `json_serializable`, remote data sources, mappers and repository implementations. Backend responses use the `ApiResponse<T>` envelope (`status`, `code`, `message`, `data`, `pagination`, `errors`), validated with `dataOrThrow()`. Repository implementations wrap calls with `SafeCall.safeApiCall<T>`, which returns the sealed `BaseResponse<T>` (`SuccessResponse` / `ErrorResponse`). Errors are parsed by `errorParser` into `AppError` subclasses (`TimeOutError`, `NoInternetError`, `BadCertificateError`, `UnauthorizedError`, `ForceLogin`, `IgnoreError`, `BadResponseError` with `code`/`data`) and carried as the throwable `AppFailure`.

- **Domain** — Framework-free entities, repository interfaces and thin use cases (for example `LoginUseCase`, `HomeUseCase`, `AddCartItemUseCase`, `PlaceOrderUseCase`, `WatchOrderTrackingUseCase`).

- **Presentation** — Screens and view models built on `flutter_bloc` cubits with sealed events. States extend the shared `BaseState<T>` (`isLoading`, `errorMessage`, `data`, `copyWith`) and are `Equatable`. `UiEventCubit<S, E>` adds a broadcast `uiEvents` stream for one-off navigation and messages (used by `OrderTrackingViewModel` and `MyOrdersViewModel`). Auth, forgot-password and product-details events/states are generated with `freezed`; the rest are plain Dart classes. Widgets listen with `BlocBuilder`, `BlocListener` and `BlocConsumer`.

Shared code lives in `lib/core/`:

- `base` — `ApiResponse<T>`, `BaseResponse<T>`, `BaseState<T>`, `UiEventCubit<S, E>`.
- `errors` — `AppError`, `AppFailure`, `ApiException`, `errorParser`.
- `network` — `SafeCall`, `AuthInterceptors`, `SecureTokenStorage`, `TokenRefreshCoordinator`, `TokenRefreshScheduler`, `TokenRefresher`.
- `auth` — `AuthSessionController`, shared logout/expired-session state.
- `di` and `modules` — `get_it` + `injectable` setup with generated `di.config.dart`; modules for Dio, API clients, location, notifications and registration (storage, image picker, uuid).
- `constants` — API endpoints, env config, app strings, URLs, icons.
- `helpers`, `localization`, `navigation`, `theme` — validators, generated `locale_keys.g.dart`, route snackbars, light/dark themes and colors.
- `services` — FCM, local notifications, notification permission, location, geocoding, image picker, device id.
- `utils` and `widgets` — custom `PaginationController<T>` and pagination views, commerce widgets, shared buttons, fields, OTP field, search field, WebView, map tile layer and shimmers.

`lib/app/` holds routing and shell layout: `AppRouter` uses `go_router` with a `StatefulShellRoute.indexedStack` bottom-navigation shell (Home, Categories, Cart, Profile) plus top-level routes for auth (`/login`, `/register`, `/forget-password` with `verification` and `reset-password`), search, addresses, checkout, payment, confirmation, orders, tracking, sessions and WebView. `AppRouter.resolveInitialLocation()` chooses `/home` or `/login` from the stored session, and a session-expired `AuthCubit` listener redirects to login.

## Project Structure

```text
lib/
├── main.dart                        # entry point: Firebase init, .env loading, DI, localization, auth-aware initial route
├── firebase_options.dart            # generated Firebase options
├── app/
│   ├── layout/
│   │   └── main_shell.dart          # bottom NavigationBar shell (Home, Categories, Cart, Profile)
│   └── router/
│       ├── app_router.dart          # GoRouter setup (StatefulShellRoute, top-level routes, page-not-found)
│       └── app_routes.dart          # route path constants
├── core/
│   ├── auth/                        # AuthSessionController shared by features that trigger logout
│   ├── base/                        # ApiResponse<T>, BaseResponse<T>, BaseState<T>, UiEventCubit<S, E>
│   ├── constants/                   # API endpoints, env config, app constants, strings, URLs, icons
│   ├── di/                          # get_it + injectable setup and generated di.config.dart
│   ├── enums/                       # notification permission status
│   ├── errors/                      # AppError types, AppFailure, ApiException, errorParser
│   ├── helpers/                     # AppValidators
│   ├── localization/                # generated locale_keys.g.dart and localized label helper
│   ├── modules/                     # injectable modules (api, dio, location, notification, register)
│   ├── navigation/                  # product navigation helper and success snackbar
│   ├── network/                     # SafeCall, AuthInterceptors, token storage, refresh and scheduler
│   ├── services/                    # FCM, local notifications, permission, location, geocoding, image picker, device id
│   ├── theme/                       # light/dark themes and colors
│   ├── utils/                       # pagination controller/views, commerce widgets, image helpers
│   └── widgets/                     # shared buttons, fields, OTP field, search field, webview, map tile, shimmers
└── features/
    ├── address/
    │   ├── api/                     # Retrofit AddressApiClient
    │   ├── data/                    # data sources, models, address_repo_impl
    │   ├── domain/                  # entities, repo, use cases (CRUD, default address, location)
    │   └── presentation/            # add/save address screens, map, default address view model
    ├── auth/
    │   ├── core/                    # shared auth repository, AuthCubit, auth bottom sheet, pending actions
    │   ├── forget_password/
    │   │   ├── api/                 # Retrofit client and remote data source
    │   │   ├── data/                # models, repo_impl
    │   │   ├── domain/              # entities, params, repo, use cases
    │   │   └── presentation/        # forgot/verification/reset pages, ForgetPasswordCubit
    │   ├── login/
    │   │   ├── data/                # api, data source, models, repo_impl
    │   │   ├── domain/              # entity, repo, use cases (login, logout, FCM token)
    │   │   └── presentation/        # login page + widgets, LoginViewModel
    │   └── register/
    │       ├── data/                # api, data source, models, repo_impl
    │       ├── domain/              # entity, gender, repo, register use case
    │       └── presentation/        # register page + widgets, RegisterViewModel
    ├── cart/
    │   ├── api/                     # Retrofit CartApiClient
    │   ├── data/                    # cart/checkout data source, models, repo_impl
    │   ├── domain/                  # cart entity, repo, cart + checkout use cases
    │   └── presentation/            # cart, checkout, confirmation screens, widgets, Cart/Checkout view models
    ├── commerce/
    │   ├── api/                     # Retrofit CommerceApiClient
    │   ├── core/                    # shared commerce app bar, tabs, product card/grid
    │   ├── data/                    # data source, models (layout, products, categories...), repo_impl
    │   ├── domain/                  # entities, home section types, repo, use cases
    │   └── presentation/            # home, category, occasion, best seller, search, product details
    ├── notification/
    │   ├── api/                     # Retrofit NotificationApiClient
    │   ├── data/                    # data source, models, repo_impl
    │   └── domain/                  # repo, FCM token sync listener, notification use cases
    ├── order/
    │   ├── core/                    # order timeline/car animations, URL launcher service
    │   ├── data/                    # order + OSRM clients, data sources (remote, FCM, OSRM), models, mappers, repo_impl
    │   ├── domain/                  # entities (order, tracking, driver...), repo, use cases, geo math
    │   └── presentation/            # my_orders and order_tracking (pages, widgets, view models)
    ├── payment/
    │   └── presentation/            # PaymentWebView and payment view model
    ├── profile/
    │   ├── data/                    # api, data source, models, repo_impl
    │   ├── domain/                  # profile entity, repo, use cases, validators
    │   └── presentation/            # profile, edit profile, language sheet, logout dialog, view models
    └── sessions/
        ├── api/                     # Retrofit SessionApiClient
        ├── data/                    # data source, models, mapper, repo_impl
        ├── domain/                  # session entity, repo, get/revoke use cases
        └── presentation/            # sessions screen + SessionViewModel
```

## Testing

Tests exist under `test/` and mirror the `lib/` structure — 130 test files in total (plus generated `*.mocks.dart` files, helpers and fixtures).

- **Covered** — core utilities (API response, endpoints, error parser, validators, app strings, auth interceptors, safe call, token refresh coordinator/scheduler, map tile layer and WebView widgets), app shell and route constants, address (data source, repo, use cases, view models), auth (data sources, repos, use cases, validators, cubit, register view model/page/widgets), cart (data source, models, repo, cart/checkout view models, screens, widgets), commerce (data source, repo, use cases, home layout, view models, home section widget), forgot password (data sources, repos, use cases, cubit), order (animations, URL launcher, FCM tracking data source, models, repo, use cases, entities, geo math, my orders and tracking view models/widgets/pages), profile, sessions, and a register page smoke test in `widget_test.dart`.

- **Not covered** — `features/notification` and `features/payment`, app bootstrap (`main.dart`), dependency injection setup, `app_router.dart` route configuration, `core/services` (notifications, FCM, location, geocoding, image picker, device id), `PaginationController`, theme, and screens/widgets not listed above (for example login and forgot-password pages, address screens, sessions screen, edit profile screen, category/occasion/search screens, payment screens).

Run the tests:

```bash
flutter test
```

To run a single feature, e.g. profile:

```bash
flutter test test/features/profile
```

Mocks are generated with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

## Getting Started

Prerequisites:

- Flutter SDK (the project targets Dart `^3.11.5`; `.fvmrc` pins Flutter `3.47.2`, and a recent Flutter 3.x toolchain is required)
- An emulator or device for running the app
- A backend API reachable at `BASE_URL`

Setup:

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

The app loads environment variables from a bundled `.env` file (`flutter_dotenv`, loaded as an asset). `BASE_URL` is required at startup. `.env.example` currently lists only `BASE_URL`, but the code also reads `MAPTILER_API_KEY` (required for the address map tiles) and an optional `OSRM_BASE_URL` (defaults to `https://router.project-osrm.org`). Loopback hosts in `BASE_URL` are rewritten for local clients (`10.0.2.2` on Android emulators, `127.0.0.1` on iOS simulators).

Native splash assets can be regenerated with:

```bash
dart run flutter_native_splash:create
```
