# Phone checklist: the ride lifecycle

The integration test (`integration_test/checklist_test.dart`) runs these steps on a
connected phone with two throwaway accounts (`sureseat-test-app-…@example.com`):

```
flutter test integration_test -d <device-id> --dart-define-from-file=env/dev.json
```

It needs the phone connected and unlocked, and `build/app/outputs/flutter-apk/app-dev-debug.apk`
present (see the README). It uninstalls the dev app at the end.

## Automated (24 steps)

| # | Step | Lifecycle transition covered |
|---|---|---|
| 01–02 | Login screen; the driver registers | |
| 03 | The driver publishes Tunis → Sousse, tomorrow, 1 seat, in the 7 Publish steps (town picker, meeting point, suggested price 7.5 DT, A/C) | ride → `scheduled` |
| 04–06 | Own ride offers Messages, not Book; sign out; the passenger registers | |
| 07 | The passenger searches Tunis → Sousse, opens the details (meeting point, A/C), books from the sheet | booking → `pending` |
| 08 | A second request is refused inside the sheet | duplicate refused |
| 09 | The passenger withdraws with a reason, then asks again | `pending` → `cancelled` (by passenger) → new `pending` |
| 10–12 | My trips timeline, private thread, Messages tab | |
| 13–15 | The driver sees the request and accepts; the full ride leaves Search, shows "Complet" in My trips | `pending` → `accepted`; ride full |
| 16–17 | The driver replies; Messages tab | |
| 18 | The driver cancels with a required reason; the ride stays, under Past, "Annulé" | ride → `cancelled`; booking → `cancelled` (by driver) |
| 19 | The passenger sees "Annulé par le conducteur" and the reason; the thread stays | nothing deleted |
| 20–21 | Rename; a session ended outside the UI returns to Login | |
| 22–24 | The passenger deletes their account (Profile → Delete my account, password again, confirm); the driver removes the test ride through the API, deletes their account and can't sign in again; the phone is left logged out | both test accounts deleted |

## By hand (transitions the server's clock drives)

These depend on time passing, so the test can't wait for them; `tool/rls_check.dart` proves the
rules on the backend. Check them once per release on the phone:

1. **Expiry.** Publish a ride leaving in 20 minutes with a second account's request left pending.
   After the departure (+ up to 5 minutes for the `sureseat-lifecycle` job), My trips shows the
   request as "Expiré" for the passenger, and the ride as "Parti" for the driver.
2. **Completion.** An accepted booking on a ride that left more than (duration, 6 h if unknown)
   + 2 h ago shows the timeline at "Trajet effectué"; the ride shows "Effectué".
3. **Late cancellation.** Cancel an accepted booking less than 24 h before departure: it is
   allowed; the seat comes back on Search.
