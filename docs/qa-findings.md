# QA Findings

Owner: QA. Bugs and quirks are reported here, never fixed by QA.
Observed against tag `baseline-handoff` (lib/ unchanged).

## ELE-13: AiClient and OverpassClient quirks

Each quirk is pinned by a characterization test.
When the behavior is changed on purpose, update the test in the same change.

| # | Area | Quirk | Pinned by | Owner to decide |
|---|---|---|---|---|
| F-1 | OverpassClient | Results are sorted by squared distance in degrees, not kilometres. Longitude is not scaled by cos(latitude), so the order can differ from true distance. | `overpass_client_test.dart` "sorting is degrees, not kilometres (known quirk)" | Backend, via `docs/contracts/hospitals.md` |
| F-2 | OverpassClient | Elements whose `lat` or `lon` is exactly 0 are dropped, as if they had no coordinates. | `overpass_client_test.dart` "drops elements whose lat or lon is exactly 0 (known quirk)" | Backend |
| F-3 | AiClient | `predict` has no timeout. A hung server leaves the call pending forever. | `ai_client_test.dart` "has no timeout: a hung request stays pending" | Backend |
| F-4 | AiClient | `detectPh` and `spermCount` use `MultipartRequest.send()`, which ignores the injected `httpClient`. Uploads use the global client, so they cannot be faked by injection. | `ai_client_test.dart` "uploads ignore the injected httpClient (known quirk)" | Backend |
| F-5 | AiClient | Uploads wrap only timeouts (60s, "took too long"). Transport errors such as `ClientException` propagate unwrapped, unlike error statuses, which become `AiClientException`. | `ai_client_test.dart` "a transport exception during upload propagates unwrapped" | Backend |
| F-6 | OverpassClient | Failures throw a bare `Exception` with the status in the message, not a typed error. Callers cannot distinguish failure kinds. | `overpass_client_test.dart` "a non-200 status throws an Exception naming the status" | Backend |
| F-7 | AiClient | An error status with a non-JSON body reports "Unexpected server response.", hiding the real status. | `ai_client_test.dart` "an error status with a non-JSON body: decode failure wins" | Backend |
| F-8 | AiClient | `ping` is true only for exactly 200, not other 2xx. | `ai_client_test.dart` "treats any other 2xx as false" | Informational |

## Test tooling notes

- `fakeAsync` is not exported by `flutter_test` and `fake_async` is not a dependency. Time-based tests use `testWidgets` with `tester.pump(duration)`.
- `XFile.fromData` has no filename, so named-upload tests write a real temp file.
