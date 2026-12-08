# TomatoCare Prediction Timeout Investigation and Fix

**Status:** The reported timeout was reproduced as a backend-unreachable connection timeout; the original manual occurrence cannot be attributed to a particular server/device state without its request logs. The real Flutter gallery → FastAPI → saved model → result-screen workflow was also exercised successfully with labeled validation images.

## Findings and root cause

The Android app uses `http://10.0.2.2:8000` by default, which is the emulator host bridge. The backend must be started on `0.0.0.0:8000` for that route. At inspection, the service was already running and binding `0.0.0.0:8000`; health checks were 200 and live predictions worked. The project does not reload the model per request: the approved model and validation reference are loaded once at FastAPI startup.

The original manual timeout was not accompanied by a timestamp, request ID, backend log, or confirmation that the service was reachable, so its precise historical cause cannot be proven. In a controlled reproduction, I stopped the identified API listener and selected a valid gallery image in the emulator. Dio reported `connectionTimeout`, `http_status=none`, and no server request ID after **10.129 s**; Flutter emitted `TimeoutFailure` and left the loading state. That reproduces the user-facing timeout when the API cannot be reached. It indicates a connection/startup/binding/host-URL problem, rather than slow feature extraction or Logistic Regression inference. It does not prove that the earlier manual run had the same server state.

With the backend running and reachable, three gallery submissions completed in **0.34–0.48 s** end to end. API processing was **114–226 ms** for these submissions. A 3,072×3,072 supported upload completed in **248 ms** direct client time. These observations make model computation an implausible explanation for a 10-second delay in the tested configuration.

## Changes made

- FastAPI now assigns or accepts a validated `X-Request-ID`, echoes it in the response, reports `X-API-Process-MS`, and logs processing stages and final status under the same ID. Logs omit image contents and user file paths.
- The API decodes uploaded image bytes once to an in-memory OpenCV BGR array, then passes that array to the existing image-quality validator and handcrafted feature extractor. This removes duplicate image decode/disk I/O while preserving the feature-extraction method.
- `features.py` and `image_validation.py` support their prior file-path input and the equivalent decoded-array input used by the API. A test compares both paths and requires identical feature vectors and quality-check results.
- Flutter now logs a request ID, file byte count, upload-completion time, API processing header, parse time, total elapsed time, HTTP status, Dio error type, and resulting state transition. It does not log image bytes or a user path.
- API CORS allows and exposes the diagnostic headers for configured browser origins. Android native requests continue to use the same API URL and multipart `file` field.
- API startup and diagnostics documentation was updated in [README.txt](D:/TomatoCare_API/README.txt).

No timeout was increased. Measured healthy requests fit comfortably within the existing 10-second connect and 30-second send/receive limits. No retry loop was added that could conceal an unreachable service. FastAPI continues to load the frozen bundle once at startup, and Flutter continues to suppress duplicate acquisition/submission while loading.

## Timing evidence

Times vary with cold start, host load, and emulator upload overhead. The “before” figures are the pre-instrumentation baseline measurements made during this investigation; they are not a benchmark guarantee. “After” is measured after the in-memory decode optimization and request diagnostics.

| Measurement | Before | After |
|---|---:|---:|
| Small image quality validation | ~1.5 ms | included in API stages; warm complete request ~21.7 ms direct client |
| Small image feature extraction | ~19.8–118.7 ms (first/cold sample through warm samples) | included in warm API total; identical 2,306-vector path |
| Small image model transform/distance/inference | ~0.5–0.8 ms | remains sub-millisecond to low milliseconds; not the bottleneck |
| 3,072×3,072 image quality + feature extraction | ~190 ms + ~56 ms | decode, quality, feature, and inference are recorded independently; total API ~227 ms |
| 3,072×3,072 request wall time | ~325 ms | **248.16 ms** direct client; HTTP 200 |
| Flutter gallery request, backend running | no correlated timings existed | **340–481 ms** total; API stage header **114–226 ms** for named success cases |
| Flutter request with backend deliberately stopped | no controlled comparison | `connectionTimeout` at **10,129 ms**, no API request ID |

For component-level timing after the change, I ran 7 warm repetitions on the named 256×256 bacterial-spot sample and report medians: upload image inspection **0.081 ms**, OpenCV decode **0.261 ms**, quality gate **0.628 ms**, 2,306-feature extraction **20.063 ms**, scaler plus centroid-distance check **0.253 ms**, and Logistic Regression `predict_proba` **0.291 ms**. Flutter’s upload-complete callback measured **216–351 ms** on the emulator; end-to-end time includes picker file access, multipart transfer, server, and Flutter parsing/state update. These helper medians are diagnostic measurements and do not replace the correlated per-request API stage logs.

The first post-restart request to the bacterial fixture took 449.29 ms direct client / 371.27 ms API-header time (cold path). Subsequent 256×256 direct requests measured 23.62 ms and 23.82 ms client time (21.69 ms and 21.92 ms API time). One repeated request took 45.87 ms client time. The API stages are logged separately to stdout by request ID, including upload read, image inspection/decode, quality validation, feature extraction, feature-distance gate, model inference, and total processing.

## Android emulator gallery tests

The original validation image files below were selected by filename in the Android system picker. The Flutter picker applies its existing max-dimension/quality settings (1,600 px, JPEG quality 90), so the bytes uploaded by Flutter can differ from the original archive bytes. No new image transformation was added by this fix.

| Selected VALIDATION sample | Expected label | Flutter/API outcome | Flutter total / API processing |
|---|---|---|---:|
| `b658ae6e-bdd0-4e49-8709-aa6afcb95c22___GCREC_Bact.Sp 5864.JPG` | bacterial_spot | Prediction shown: bacterial spot; model score displayed as 99.9% | 340 ms / 114 ms in correlated request log |
| `b461fd42-7a0c-4b61-adb5-278f77dbc61a___RS_Late.B 5404.JPG` | late_blight | Prediction shown: late blight; model score displayed as 96.6% | 395 ms / 218 ms |
| `b3ff240c-bcdd-4926-9e87-c515cd6c2971___GH_HL Leaf 409.JPG` | healthy | Healthy result shown; UI score 100% is a model score, not guaranteed correctness | 481 ms / 226 ms |

The separate exact-byte API diagnostic test uses three named VALIDATION archive samples. Bacterial spot was accepted as `bacterial_spot` at 99.94%; the selected early-blight sample was rejected as `uncertain_prediction` (HTTP 422); healthy was accepted as `healthy` at 100%. These are validation-path checks, not new TEST-set metrics. The early-blight rejection demonstrates the rejection state in the live API; Flutter’s mapping of that response is covered by the existing API/state tests. The selected healthy UI image should not be read as evidence that the model is calibrated: “model score” is not diagnostic certainty.

The emulator’s gallery black image produced HTTP 422 `low_quality_image` and Flutter transitioned to `LowQualityImageFailure`; the screen shows the retry guidance and no disease result. When the API was stopped, a gallery request produced Dio `connectionTimeout` and Flutter transitioned to `TimeoutFailure`; the UI displayed Arabic and English retry text and stopped loading. After restarting the API, I clicked the on-screen retry action: it resubmitted the same selected image and succeeded in **240 ms** total / **64.74 ms** API processing, then reached the success state.

Screenshots captured during emulator verification are in `Results/timeout_evidence/`.

## API checks and results

Executed with the existing backend virtual environment:

```powershell
cd D:\TomatoCare_API
& .\.venv\Scripts\python.exe .\tests\prediction_timeout_diagnostics.py
& .\.venv\Scripts\python.exe .\tests\live_api_smoke.py
```

Both passed. Checks covered health and CORS/request-ID headers; valid validation-image prediction; repeated request; black, white, uniform, severely blurred, and synthetic-noise rejection; dimensions; unsupported extension; unreadable and empty content; >10 MB upload; missing multipart field; missing model health/prediction responses; feature parity; black rejection; and a supported 3,072×3,072 image. Expected HTTP statuses (200, 400, 413, 415, 422, 503) and structured error codes were asserted.

The black image returned 422 `low_quality_image` in 1.63 ms API time in the direct diagnostics run. The 3,072×3,072, 737,595-byte image returned 200 in 227.01 ms API time / 248.16 ms client time. This is a transport/performance stress sample, not a labeled evaluation.

## Flutter checks and results

Executed on the existing Flutter project:

```powershell
cd D:\FlutterProjects\leaf_scan
flutter analyze
flutter test
```

`flutter analyze` reported no issues. `flutter test` passed all 142 tests with 1 optional test skipped. Coverage includes response parsing, HTTP status/error mapping, timeouts, socket failures, Cubit transitions/duplicate protection, navigation, and result rendering. An Android emulator was available and used for actual gallery-to-result, rejection, and stopped-server UI checks. The emulator application launched; actual UI evidence is retained in the screenshot directory above.

The instrumented app was compiled/launched on the emulator through `flutter run` and completed the real UI tests above. Two separate `flutter build apk --debug` invocations reached the Gradle `assembleDebug` phase but neither returned a final completion status or updated the APK artifact in this tool environment; therefore the standalone APK-build result is **not independently verified** here.

## Model and scope preservation

- Approved model SHA-256 before/after verification: `A3406127E60EFAA66DCDCFDD3F4923E3008F07093B4968CC0F564842622A826A`.
- The API model copy has the same SHA-256.
- The model was loaded from the existing artifact; it was **not retrained, replaced, overwritten, or modified**.
- The model still receives exactly 2,306 handcrafted features through its existing scaler and Logistic Regression pipeline.
- No dataset images or split files were changed; no TEST images were used to tune thresholds or select policy.
- No Deep Learning framework, dependency, model, or feature extractor was introduced.

## Files changed or added

- Modified `D:\TomatoCare_API\main.py` — request correlation/timings and one decode reused across existing validators/features.
- Modified `D:\TomatoCare_API\features.py` — accepts decoded BGR arrays while preserving file-path feature behavior.
- Modified `D:\TomatoCare_API\image_validation.py` — accepts decoded BGR arrays while preserving file-path validation behavior.
- Modified `D:\TomatoCare_API\tests\live_api_smoke.py` — asserts diagnostic headers and request ID/CORS behavior.
- Added `D:\TomatoCare_API\tests\prediction_timeout_diagnostics.py` — named validation, parity, repetition, black, and large-image test.
- Modified `D:\TomatoCare_API\README.txt` — startup and diagnostic logging notes.
- Modified `D:\FlutterProjects\leaf_scan\lib\features\leaf_scan\data\datasources\leaf_scan_remote_data_source.dart` — request/upload/response/error timing logs and request IDs.
- Modified `D:\FlutterProjects\leaf_scan\lib\features\leaf_scan\presentation\cubit\leaf_scan_cubit.dart` — loading/completion transition timestamps.
- Added this report and emulator screenshots under `D:\Downloads\TomatoCare_Submission\Results\timeout_evidence\`.

## Remaining limitation

The precise cause of the earlier manual session is unverified because no device log/request ID or timestamped backend log from that session was supplied. The controlled test proves the app times out after 10 seconds if the backend cannot be reached; it does not prove why the server was unreachable in the earlier run. If the issue recurs while the backend is believed to be running, record the Flutter `prediction_start` and `prediction_http_failed` lines (including Dio type and request ID), the backend log lines with that same request ID, and the backend `/health` response. A missing server-side request ID points to address/connectivity/startup before FastAPI receives the upload; matching IDs with long stage timings point to a server processing bottleneck.

## Reproduction commands

Start the backend in one PowerShell window:

```powershell
cd D:\TomatoCare_API
& .\.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8000
```

Run API checks in a second window:

```powershell
cd D:\TomatoCare_API
& .\.venv\Scripts\python.exe .\tests\prediction_timeout_diagnostics.py
& .\.venv\Scripts\python.exe .\tests\live_api_smoke.py
```

Run the app on an Android emulator in a third window:

```powershell
cd D:\FlutterProjects\leaf_scan
flutter run --no-pub -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Then choose an image from Gallery. For Windows desktop, set `API_BASE_URL` to `http://127.0.0.1:8000` (or the actual reachable host).

Flutter checks/build commands:

```powershell
cd D:\FlutterProjects\leaf_scan
flutter analyze
flutter test
flutter build apk --debug
```
