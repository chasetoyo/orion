# Orion — app flow, structure and network

How the app decides what to show, where the code lives, and exactly what goes
over the wire on launch and on sign-in.

---

## 1. Boot sequence

`main.dart` does nothing but await `bootstrap()` and hand the resulting
overrides to `ProviderScope`. Everything the widget tree assumes is already in
place happens first:

```
main()
 └─ bootstrap()
     ├─ WidgetsFlutterBinding.ensureInitialized()
     ├─ SystemChrome.setPreferredOrientations(portrait)
     ├─ AppConfig.fromEnvironment()          ← --dart-define values
     ├─ SharedPreferencesStore.open()        ← theme mode, units
     ├─ Firebase.initializeApp()             ← skipped if placeholders unset
     └─ crash reports and analytics          ← on only in prod release builds
 └─ runApp(ProviderScope(overrides, OrionApp))
```

If the Firebase placeholders in `core/config/firebase_options.dart` are still
empty, `firebaseReadyProvider` stays false and `authServiceProvider` returns
`UnconfiguredAuthService` instead of `FirebaseAuthService`. The app boots
normally; every auth action returns a `ConfigurationFailure` that the sign-in
screen renders inline. **Startup never fails because configuration is missing.**

---

## 2. Screen flow

`AuthGate` is the only thing that decides between signed-out, unconfirmed and
signed-in. Screens never navigate on sign-in or sign-out — they change auth
state, the gate rebuilds, and the tree swaps. There is no route stack to unwind.

```mermaid
flowchart TD
    A[main] --> B[AuthGate<br/>watches authStateProvider]

    B -->|AsyncLoading| S[Blank, under SplashOverlay]
    B -->|data: null| I[SignInScreen]
    B -->|data: user, email unconfirmed| V[VerifyEmailScreen]
    B -->|data: user, email verified just now| EV[EmailVerifiedScreen]
    B -->|data: user, email confirmed| H[HomeShell]
    B -->|error| I

    I -->|Create account| U[SignUpScreen]
    I -->|Forgot password| F[ForgotPasswordScreen]
    U -->|back| I
    F -->|back| I

    U -.->|sign-up succeeds<br/>+ verification email sent| B
    I -.->|sign-in succeeds| B
    V -.->|confirmation detected| B
    V -->|Use a different account| SO([signOut]) -.-> B
    EV -.->|Continue| B
    EV -->|Back to sign in| SO

    H --> T1[Tracks]
    H --> T2[Sessions]
    H --> T3[Live]
    H --> T4[Profile]
    T4 -->|404: no profile yet| PE[Set up your profile]
    T4 -->|profile loaded| PD[Profile detail]
    PE --> PF[ProfileEditorScreen<br/>create]
    PD -->|Edit| PF2[ProfileEditorScreen<br/>edit]
    H -->|hamburger| D[AppDrawer]
    H -->|title bar / drawer| ST[SettingsScreen]
    D -->|Devices| DV[DevicesSettingsScreen]
    D -->|Sign out sheet| SO
    ST -->|Sign out sheet| SO
```

Dotted arrows are state changes, not navigation.

### Auth states

| `AsyncValue<AuthUser?>` | Screen | Notes |
|---|---|---|
| `loading` | Blank | Covered: `SplashOverlay` sits over the whole app from launch until this resolves and the logo has finished, once per launch |
| `data(null)` | `SignInScreen` | Signed out |
| `data(user)` with `isEmailVerified == false` | `VerifyEmailScreen` | No way past it but the emailed link |
| `data(user)` whose email was verified while the app watched | `EmailVerifiedScreen` | Once, until Continue (`justVerifiedProvider`) |
| `data(user)` with `isEmailVerified == true` | `HomeShell` | |
| `error` | `SignInScreen` | Provider unreachable; the failure is described again on submit |

---

## 3. Email confirmation

Sign-up sends the confirmation email immediately, so the screen the user lands
on is already waiting rather than asking them to request one. Signing in with an
account that was never confirmed lands on the same screen, without resending.

**There is no push hook for this.** No identity provider tells a device that a
link in an email was clicked, so the app asks:

```mermaid
sequenceDiagram
    participant U as User
    participant V as VerifyEmailScreen
    participant C as EmailVerificationController
    participant A as AuthService
    participant G as AuthGate

    Note over C: 5s ticker starts with the screen
    loop every 5s while the screen is open
        C->>A: refreshUser()
        A-->>G: emit AuthUser on authStateChanges
    end

    U->>U: opens the link in a mail app
    U->>V: returns to Orion
    Note over C: didChangeAppLifecycleState(resumed)
    C->>A: refreshUser()
    A->>A: user.reload()
    A-->>G: emit AuthUser(isEmailVerified: true)
    G->>G: rebuild → EmailVerifiedScreen
```

Three things trigger a check: the 5-second poll, app resume (the one that
matters — the user has just come back from their inbox), and the **Verify
email** button. All three funnel into `AuthService.refreshUser()`, which
is contractually required to emit on the auth stream even when nothing changed,
so the gate is the single place that reacts.

Verification and password reset emails can each be sent to an address once every
60 seconds (`resendWaitProvider`), sign-up's own email included. The countdown
outlives the screen, but not the app. It is there because providers
rate-limit verification emails and a countdown is friendlier than a
`too-many-requests` error.

The controller never navigates.

---

## 4. Token lifecycle and the 401 path

Perseus verifies a Firebase ID token on every `/api/v1` route. Those tokens are
short-lived, so rather than tracking expiry the app lets a request fail once,
refreshes, and replays it.

```mermaid
sequenceDiagram
    participant F as Feature
    participant H as HttpService (Dio)
    participant I as AuthInterceptor
    participant T as AuthTokenProvider
    participant A as AuthService
    participant P as Perseus

    F->>H: get('/api/v1/users/me')
    H->>I: onRequest
    I->>T: token()
    T->>A: idToken()
    A-->>T: <token>
    I->>P: GET + Authorization: Bearer <token>
    P-->>I: 401

    I->>T: token(forceRefresh: true)
    T->>A: idToken(forceRefresh: true)
    A-->>T: <fresh token>
    I->>P: replay GET + Bearer <fresh token>

    alt 2xx
        P-->>F: decoded body
    else 401 again
        P-->>I: 401
        I->>T: onAuthenticationLost()
        T->>A: signOut()
        A-->>F: auth stream emits null → SignInScreen
    end
```

Details that matter:

- The replay is marked in `Options.extra`, so `onRequest` skips token injection
  on the way through — otherwise it would fetch a token again and could
  overwrite the fresh one with a stale cached value.
- Exactly one retry. There is no loop.
- Both the response path (`onResponse`, the usual one, since `validateStatus`
  lets non-2xx through) and the error path (`onError`) run the same recovery, so
  the retry doesn't depend on which way the 401 arrived.
- `authenticated: false` requests (`/health`, `/version`) are skipped entirely.

### When the app signs you out automatically

Handled in `AuthTokenProviderAdapter`. A session the app cannot produce a token
for is not a session, so rather than sitting signed-in and failing every
request, it signs out and the gate returns to the auth flow.

| Situation | Signed out? |
|---|---|
| Token fetch fails — account disabled or deleted, session revoked, config missing | **Yes** |
| A user is present but the provider returns no token | **Yes** |
| A replay with a freshly refreshed token still returns 401 | **Yes** |
| `/users/me` answers with a 401 or a 404, or a success that can't be read, at launch or sign-in (`accountCheckProvider`) | **Yes** |
| `/users/me` answers with a 403, a 429, any other 4xx or a 5xx | No — the app opens offline |
| `/users/me` gets no answer within `AppConfig.longestWait` (10 s) | No — the app opens offline |
| Token fetch fails for any other reason — offline, rate limited, a fault at Firebase | No — it may pass |
| Token fetch fails with `TimeoutFailure` | No — same |
| A 403 from any other route | No — the session is fine; that account may not do that |
| No token and nobody signed in | No — that's just an anonymous request |

A request whose token could not be fetched is never sent. Without one it would
earn a 401, and the launch check would read that as a rejected account.

`FirebaseAuthService` gives every call `AppConfig.longestWait` too: the SDK's own
wait is up to a minute, and it cannot be configured.

Being offline must not log anyone out: the token is very likely still valid and
the next attempt will succeed. Everything else means the session cannot be
recovered on this device.

---

## 5. What actually goes over the wire

### Cold launch, already signed in

| # | Request | Layer | Notes |
|---|---|---|---|
| 1 | Local disk read | Firebase SDK | Persisted session restored from device storage |
| 2 | `POST securetoken.googleapis.com/v1/token` | Firebase SDK | ID-token refresh, only if the cached one is stale. **Not** through `HttpService` |
| 3 | `GET /api/v1/users/me` | `HttpService` | `AuthGate` waits for it before building `HomeShell` |
| 4 | `GET /api/v1/profiles/{user_id}` | `HttpService` | Chained off 3 — the internal UUID addresses the profile |

**Perseus calls on launch: two, in sequence.** Everything before the gate
resolves is Firebase's own traffic on its own channel — it does not pass
through `HttpService`, carries no `AppFailure` mapping, and is not affected by
`API_BASE_URL`.

If the user is signed out, or signed in but unconfirmed, **zero** Perseus
requests are made. The confirmation screen talks only to Firebase.

### Sign-in

| # | Request | Layer | Notes |
|---|---|---|---|
| 1 | `POST identitytoolkit.googleapis.com/…:signInWithPassword` | Firebase SDK | |
| 2 | `GET /api/v1/users/me` | `HttpService` | Only if the account is confirmed, since the `AuthGate` waits for it before building `HomeShell` |
| 3 | `GET /api/v1/profiles/{user_id}` | `HttpService` | As above |

### Saving a profile

| # | Request | When |
|---|---|---|
| 1 | `POST /api/v1/profile` | No profile existed — the create case |
| 1 | `PUT /api/v1/profile` | A profile existed — partial update, unset fields untouched |
| 2 | `PUT` or `DELETE /api/v1/profile/photo` | Only when the driver chose or removed a photo. If it fails, the names stay saved and the screen stays open to retry |
| 3 | `GET /api/v1/profiles/{user_id}` | The provider is invalidated after a save, so the detail screen reloads |

### Opening the profile

| # | Request | When |
|---|---|---|
| 1 | `GET /api/v1/me/stats` | Every time `ProfileScreen` opens, and again when a sync changes the sessions. The saved totals show meanwhile |
| 2 | `GET /api/v1/me/stats` | Every 5 seconds for up to a minute while the answer says `updating` |

The best score, average score, top speed and tracks are not fetched. They come
from the session list already on the phone.

### Sign-up

| # | Request | Layer | Notes |
|---|---|---|---|
| 1 | `POST identitytoolkit.googleapis.com/…:signUp` | Firebase SDK | |
| 2 | `POST identitytoolkit.googleapis.com/…:sendOobCode` | Firebase SDK | The confirmation email |
| 3 | *(none to Perseus)* | — | See below |

The app never calls `POST /api/v1/users`. Per the API contract that route is
admin-only and is called by a Cloud Function on Firebase user creation, so the
backend user record already exists by the time the app asks for it.

### Where those two calls come from

`ProfileScreen` watches `profileProvider`, which awaits `backendUserProvider`.
`HomeShell` uses an `IndexedStack` so all three tabs (Sessions, Timer, Tracks) build immediately — the
calls fire on entering the shell, not on tapping the Profile tab.
`GET /users/me` resolves the bearer token to the internal user UUID, and
`GET /profiles/{user_id}` needs that UUID, so the two are strictly sequential.

Neither re-fires on a token refresh. `backendUserProvider` watches
`currentUserProvider` rather than `authStateProvider` — the latter starts as
`AsyncLoading` and flips to `AsyncData`, which would rebuild the provider and
fire a **second identical request on every launch**. The former reports the
service's cached user during that window, so the value is stable. Repeat
emissions carrying an equal `AuthUser` are filtered by `distinct()` in
`FirebaseAuthService` plus value equality on `AuthUser`.

### The 404 branch

`GET /api/v1/profiles/{user_id}` returning 404 is the **normal state of a new
account**, not a failure. `profileProvider` maps `NotFoundFailure` to null and
rethrows everything else, so the screen has three states — loading, no profile
yet, and a profile — and only the third and a genuine error look like errors.

### Endpoints wired but not yet called

`services/api/api_endpoints.dart` carries the full Perseus surface — tracks,
track configs, sessions, laps, samples, summaries, profiles. Only the account
endpoints have a typed client (`AccountApi`) so far. Adding a client is: name
the path in `ApiEndpoints`, write a `fromJson` using the `JsonReader`
extension, hand `HttpService` a decoder.

---

## 6. File structure

```
lib/
├── main.dart                       runApp, nothing else
├── bootstrap.dart                  pre-runApp setup → ProviderScope overrides
├── app.dart                        MaterialApp: themes, l10n, AuthGate
│
├── core/                           cross-cutting, feature-agnostic
│   ├── config/
│   │   ├── app_config.dart         --dart-define values, typed
│   │   └── firebase_options.dart   PLACEHOLDER — flutterfire configure
│   ├── localization/
│   │   ├── strings_context.dart    context.strings
│   │   └── date_formatting.dart    locale-aware month and date labels
│   ├── result/
│   │   ├── result.dart             Ok / Err
│   │   └── app_failure.dart        failure hierarchy + describe(strings)
│   ├── units/
│   │   ├── measurements.dart       Distance/Speed value objects, date spinner ranges
│   │   └── measurement_labels.dart per-UnitSystem display strings
│   ├── storage/
│   │   ├── key_value_store.dart    interface + prefs and in-memory impls
│   │   └── storage_providers.dart
│   └── theme/
│       ├── app_colors.dart         raw palette + AppPalette (per brightness)
│       ├── app_typography.dart     type scale, tabular-figure numerics
│       ├── app_spacing.dart        AppSpacing / AppRadii / AppDurations
│       ├── app_gradients.dart      two-stop gradients only
│       ├── app_theme.dart          ThemeData, context.palette
│       └── theme_controller.dart   light/dark/system, persisted
│
├── l10n/
│   ├── app_en.arb                  every user-visible string
│   └── generated/                  flutter gen-l10n output (committed)
│
├── services/                       the outside world, behind interfaces
│   ├── auth/
│   │   ├── auth_service.dart       ← the identity interface
│   │   ├── auth_user.dart          provider-neutral user
│   │   ├── auth_providers.dart     ← THE SWAP POINT
│   │   ├── auth_token_provider_adapter.dart   auth → http bridge, auto sign-out
│   │   ├── unconfigured_auth_service.dart     stands in without config
│   │   └── firebase/
│   │       └── firebase_auth_service.dart     only file importing firebase_auth
│   ├── http/
│   │   ├── http_service.dart       ← the transport interface + Decode helpers
│   │   ├── auth_token_provider.dart           how transport asks for a token
│   │   ├── http_providers.dart     ← THE SWAP POINT
│   │   └── dio/
│   │       ├── dio_http_service.dart          only files importing dio
│   │       └── auth_interceptor.dart          bearer + 401 refresh-and-replay
│   ├── media/
│   │   ├── photo_picker.dart       ← the camera/library interface
│   │   ├── profile_photo_store.dart← this device's copy of the photo
│   │   ├── image_picker_photo_picker.dart  only file importing image_picker
│   │   └── media_providers.dart    ← SWAP POINTS
│   └── api/
│       ├── api_endpoints.dart      every Perseus path, in one place
│       ├── account_api.dart        typed client for users/profile
│       └── models/
│           ├── json.dart           null-tolerant readers (Go omits zero values)
│           ├── api_user.dart
│           └── api_profile.dart
│
├── features/
│   ├── splash/splash_overlay.dart  covers the app until the session is known
│   ├── splash/splash_screen.dart   the logo animation
│   ├── auth/
│   │   ├── application/
│   │   │   ├── auth_form_controller.dart          sign in / up / reset
│   │   │   ├── email_verification_controller.dart poll + lifecycle watcher
│   │   │   ├── just_verified_controller.dart      verified, not continued yet
│   │   │   ├── resend_wait.dart                   60s between emails
│   │   │   └── field_validators.dart
│   │   └── presentation/
│   │       ├── auth_gate.dart      ← the only signed-in/out decision
│   │       ├── sign_in_screen.dart
│   │       ├── sign_up_screen.dart
│   │       ├── forgot_password_screen.dart
│   │       ├── verify_email_screen.dart
│   │       ├── email_verified_screen.dart
│   │       └── widgets/auth_layout.dart
│   ├── shell/
│   │   ├── shell_tab.dart          the three destinations: Sessions, Timer, Tracks
│   │   └── presentation/
│   │       ├── home_shell.dart     menu drawer + IndexedStack + floating glass tab bar
│   │       └── widgets/app_drawer.dart
│   ├── tracks/ · sessions/ · live/     placeholder tabs with empty states
│   ├── profile/
│   │   ├── application/
│   │   │   ├── profile_providers.dart      fetch, 404 → null
│   │   │   ├── profile_editor_controller.dart  create/edit + photo
│   │   │   ├── driver_stats_controller.dart    all-time totals: saved first, then fetched
│   │   │   └── driver_history.dart     best score, top speed and tracks, from the saved sessions
│   │   └── presentation/
│   │       ├── profile_screen.dart         loading / none / detail
│   │       ├── profile_editor_screen.dart  create and edit, one screen
│   │       ├── driven_tracks_screen.dart   every track driven, best lap per layout
│   │       ├── score_history_screen.dart   every scored session
│   │       └── where_you_drove_screen.dart totals split by track
│   └── settings/                   theme, units, account — all via sheets
│
└── widgets/                        the shared Rl* library
    ├── rl_scaffold.dart · rl_backdrop.dart
    ├── rl_app_bar.dart · rl_tab_bar.dart · rl_icon_button.dart
    ├── rl_button.dart · rl_text_field.dart · rl_pressable.dart
    ├── rl_sheet.dart               showRlSheet — the app has no dialogs
    ├── rl_spinner.dart             wheel pickers with fling momentum
    ├── rl_avatar.dart              circular photo from a file on this device
    ├── rl_notice.dart · rl_empty_state.dart · rl_list_row.dart
    └── rl_logo.dart                custom-painted mark

test/
├── support/fake_auth_service.dart  in-memory AuthService
├── core/result_test.dart
├── support/scripted_http_service.dart  answers HttpService from a script
├── core/measurements_test.dart
├── features/
│   ├── auth_form_controller_test.dart
│   ├── auth_gate_test.dart
│   ├── verify_email_test.dart
│   ├── profile_test.dart           providers, models, 404 branch
│   └── profile_screen_test.dart    the three states, units, spinners
└── services/
    ├── dio_http_service_test.dart
    └── auth_token_provider_adapter_test.dart
```

**Dependency direction:** `features` → `services` → `core`. Never the reverse.

---

## 7. The two swap points

Everything above depends on `AuthService` and `HttpService`, never on Firebase
or Dio. Replacing either is one new class and one line:

```dart
// services/auth/auth_providers.dart
final authServiceProvider = Provider<AuthService>((ref) {
  return FirebaseAuthService.instance();   // ← the only line that names a vendor
});

// services/http/http_providers.dart
final httpServiceProvider = Provider<HttpService>((ref) {
  return DioHttpService.create(...);       // ← likewise
});
```

`package:firebase_auth` is importable only under `services/auth/firebase/`;
`package:dio` only under `services/http/dio/`. The transport receives tokens
through `AuthTokenProvider` and knows nothing about auth, so swapping the
identity provider leaves the HTTP layer completely untouched — and vice versa.

---

## 8. The profile feature

### Three states, one endpoint

`GET /api/v1/profiles/{user_id}` decides what `ProfileScreen` shows:

| Result | Screen |
|---|---|
| in flight | spinner |
| **404** | "Set up your profile" — an empty state with a create action |
| 2xx | photo, name, username, measurements, edit action |
| any other failure | described inline, with a retry |

`ProfileEditorScreen` serves create and edit alike; the only difference is
`POST /api/v1/profile` versus `PUT /api/v1/profile` and the title. The screen
itself does not branch.

### Units

One preference — `UnitSystem`, in Settings — governs speed and distance
together. Conversion happens only at the display edges, through the `Distance`
and `Speed` value objects.

### Spinners

`RlSpinner` wraps `ListWheelScrollView` with `FixedExtentScrollPhysics`, which
is what supplies the fling momentum and the snap to a whole item. On top of
that: the palette, a shallow `diameterRatio` so the barrel doesn't read as a
toy, an accent band marking the selection across all columns, and a
`HapticFeedback.selectionClick` per row so the wheel is felt as well as seen.

`showRlSpinnerSheet` takes a `columnsBuilder` rather than a fixed column list,
so one column can depend on another. The session date picker uses it: the day
column is rebuilt from the selected month and year, and a wheel left out of
range — 31 January, then February — animates back to the last valid entry
rather than returning an impossible date.

### Photo

Circle preview, sourced from camera or library through the `PhotoPicker`
interface (`image_picker` is confined to `services/media/`). The picked image
is downsized on the way in — a 12-megapixel capture is pointless for a 96px
avatar.

The photo is a draft until Save, like the text fields. Save then uploads the
file itself to `PUT /api/v1/profile/photo`. Perseus stores it without its
metadata, location included, and answers with a `profile_photo_url` that
changes whenever the photo does.

`localProfilePhotoProvider` turns that URL into a file on this device. It uses
the copy `ProfilePhotoStore` keeps under the URL, or downloads the photo from
`GET /api/v1/profiles/{user_id}/photo` with the driver's token. So it shows with
no signal, and a photo changed on another phone is picked up with the profile.

---

## 9. The tracks feature

### Local-first

Sorting, searching and filtering all run against the **local database**, never
the API. Two reasons, both forced: distance sorting needs the driver's position,
which the server does not have; and the server's `track_type` filter is
single-valued and ignores the `types[]` array, so multi-select could not work
server-side anyway.

```
Tracks tab first build → sync (paged HTTP) → drift → filter/sort → UI
                                               ↑
                                        device position
```

The consequence is the point: the list works at a paddock with no signal, and
no keystroke waits on a request.

### Sync

Every request sends `exclude_kart_only=true`, so a track that takes karts and
nothing else never reaches the phone. One that takes both stays. The sync also
drops any that arrive anyway, from a Perseus without that filter.

Runs when the Tracks tab first builds, **not** in `bootstrap` — the track
endpoints are authenticated, and at bootstrap there is no token yet.

| Condition | Action |
|---|---|
| Nothing stored, or no full fetch on record | Full fetch, `replaceAll` |
| Otherwise | `?updated_after=<newest stored updated_at>`, `upsertTracks` |

Both paths page with `limit=100` until a page comes back short. A full fetch
happens on a new install and after signing in, and never on a timer.

**The diff never reports a removed track.** `ListWithConfigs` hard-codes `WHERE
deleted = false`, so `updated_after` can only add or change rows. Each page
therefore carries `catalog_count`, the size of the whole catalog under the same
filters. Once the diff is stored, a different number of tracks on the phone
means something was missed:

1. Fetch `/tracks/ids`, every id under the same filters.
2. Delete the stored tracks that are not in it.
3. Fetch the ones the phone lacks by id, at most 20 in one sync.

This runs once per sync and never loops. If the id list fails, or is empty or
shorter than its own `count`, nothing is deleted and the next sync tries again.
A Perseus that sends no `catalog_count` skips all of it. A removed *layout*
needs none of this: it touches its track's `updated_at`, and the diff replaces
a track's layouts whole.

Two things sync deliberately gets right:

- **Duplicates are collapsed.** Offset pagination over a name-ordered list can
  return the same track on two pages if rows shift between requests. The
  controller de-duplicates by id and the store inserts with `insertOrReplace`,
  so a repeat can't abort a sync.
- **A partial fetch is discarded.** If page three fails, pages one and two are
  thrown away rather than written over a complete catalog. Sync failure is
  never fatal: the list renders from what is already stored, under a quiet
  `RlNotice`.

### Layout drawing

Layouts are **drawn from each configuration's own geometry**, not downloaded.

`sample_driving_line` is a closed Bézier path — `points[]` with `prev`/`next`
control handles — so the racing line renders exactly, via `Path.cubicTo`.
Roughly half the seeded configurations have none, so there is a fallback chain:

```
sample_driving_line → closed polyline through corners → neutral placeholder
```

Coordinates are projected equirectangularly with a `cos(latitude)` correction
(without it, a circuit at 46° north comes out a third too wide), then normalised
into a 0..1 box with the aspect ratio preserved and the shape centred. That
projection is memoised per configuration and each row sits in a
`RepaintBoundary`, so flinging the list doesn't re-project anything.

Cloud-rendered images were considered and rejected: they need object storage, a
render pipeline and cache invalidation, they don't work offline, they can't
follow the light/dark palette — and they hit the identical data gap, since a
configuration with no geometry can't be rendered server-side either.

### What the list shows

Drawn layout, name, `country · type`, and distance from the driver.

**There is no city** — `model.Track` stores `country` only. Country and type
stand in until Perseus grows the column.

Distance and lap length both resolve through `UnitSystem`, and length switches
unit at a kilometre so a kart circuit reads "486 ft" rather than "0.09 mi".
Default order is distance; with no position — denied, or still resolving — it
falls back to alphabetical and the filter sheet says why, rather than
presenting an arbitrary order and calling it distance.

### A note on the floating header

`RlFloatingHeaderDelegate` is a bare `SliverPersistentHeaderDelegate`, not a
`SliverAppBar` — same mechanism, none of the Material app-bar chrome the house
rules keep out of feature code.

One trap worth recording: a floating header with a `snapConfiguration` **also
needs a `vsync`**, which `SliverAppBar` supplies internally. Without it the
header hides on scroll-down and silently never comes back. That is why `vsync`
is a required constructor argument rather than an optional one.

---

## 10. Perseus follow-ups

Does not block the app.

1. **Add `city`.** A migration and model field are easy; backfilling 295 seeded
   tracks with real city names is the actual work, and that data isn't in the
   seed file today.
