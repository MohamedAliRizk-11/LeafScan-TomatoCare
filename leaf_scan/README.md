# TomatoCare Flutter client

The app labels the Logistic Regression output as a model score rather than
diagnostic certainty. Poor-quality and uncertain API responses show bilingual
guidance and a retry action. The available positive-only dataset does not let
the app prove that an arbitrary image contains a tomato leaf. See the ML
project's `CRITICAL_INPUT_VALIDATION_AUDIT.md` for test scope and limitations.

This Android/iOS Flutter client sends a user-selected tomato leaf photo to the
TomatoCare FastAPI service. It displays the disease name and model score
returned by the saved Logistic Regression model after the API input gates
accept the image; the client has no local or hardcoded disease predictions.

## Application flow

- `presentation`: Arabic scan and category screens, camera screen, preview,
  loading/error states, and result screen.
- `LeafScanCubit`: serializes acquisition, prevents duplicate submissions,
  tracks loading/success/failure, and supports retry/reset.
- `ImageSourceService`: camera permission, camera capture, gallery selection,
  and local-file checks.
- `LeafScanRemoteDataSource`: multipart POST to `/predict` using the `file`
  field, request timeouts, and structured HTTP/transport error mapping. The
  Android emulator default API URL is centralized as `http://10.0.2.2:8000`;
  override it with `--dart-define=API_BASE_URL=...` for other targets.
- `LeafScanRepository`: validates response class names against the API class
  registry and maps the actual model score into the result view. Low-quality
  and uncertain responses are shown as retryable failures, never as disease
  results.

The category illustrations are optional; category tiles use a safe icon
placeholder when no image asset is present. JPG/JPEG and PNG are the supported
upload formats. The server validates image contents and enforces a 10 MB cap.

## Requirements and setup (Windows PowerShell)

Install Flutter 3.38.x with Dart 3.10.8 or compatible, Android Studio and an
Android SDK. From the project directory:

```powershell
cd D:\FlutterProjects\leaf_scan
flutter pub get
flutter analyze
flutter test
```

Start the API first (see `D:\TomatoCare_API\README.txt`). The default Android
emulator address is `http://10.0.2.2:8000`:

```powershell
flutter devices
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

For a physical Android phone, connect it and the server computer to the same
network, then use the computer's reachable LAN address:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
```

Replace that example address with the actual computer IP. Android debug builds
allow cleartext HTTP for local development. Configure HTTPS and remove that
allowance before public release. iOS builds require macOS/Xcode. The project
includes camera/photo-library usage descriptions and local-network transport
configuration for a development API; iOS compilation and device behavior still
need verification on macOS.

## Permissions and behavior

The app requests camera access when the camera action is used. Gallery selection
uses the platform image picker. The chosen image is previewed and submitted;
the returned class and model score are displayed with retry and navigation
actions. The score is a raw classifier probability, not diagnostic certainty.

When the server runs on another computer, configure the firewall and bind the
API to a reachable interface. Do not expose the development server publicly
without authentication and TLS.
