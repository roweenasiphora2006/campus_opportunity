# Mobile push notifications

The Flutter app uses FCM for Android/iOS delivery. Supabase sends one FCM
message after a row is inserted into `public.notifications`.

## Firebase setup

1. Create a Firebase project and register the Android and iOS apps using the
   application IDs in `android/app/build.gradle.kts` and the iOS Runner target.
2. In the Firebase Console, enable Cloud Messaging. For iOS, add an APNs
   authentication key under the Firebase project's Cloud Messaging settings.
3. From the Flutter project root, install FlutterFire CLI and configure the
   project:

   ```powershell
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

   Select Android and iOS. Keep the generated platform configuration files in
   the project, but do not commit a Firebase service-account private key.

## Supabase setup

1. Apply `migrations/20261223000000_student_push_tokens.sql` in the Supabase
   SQL Editor. It creates the token table and limits student access to their
   own device tokens.
2. Deploy the function:

   ```powershell
   supabase functions deploy send-push --no-verify-jwt
   ```

3. In Supabase Edge Function secrets, set:
   - `FIREBASE_SERVICE_ACCOUNT_JSON` to the Firebase service-account JSON
     contents. Create this key in Firebase Console → Project settings →
     Service accounts. Keep it in Supabase secrets only.
   - `PUSH_WEBHOOK_SECRET` to a long random value.

   Supabase supplies `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge
   Functions. Do not place the Firebase service-account key or service-role
   key in the Flutter app.

4. In Supabase Database Webhooks, create a webhook for **INSERT** on
   `public.notifications`, targeting the `send-push` Edge Function. Add the
   header `x-push-webhook-secret` with the same value as
   `PUSH_WEBHOOK_SECRET`.
5. Apply `migrations/20261231000000_notify_students_for_published_opportunities.sql`.
   It creates one notification for each student with a registered app device
   when an opportunity is first published. Draft opportunities do not notify
   students until their status changes to `published`.

## Run on Android/iOS

Push is off by default so the app can still run before Firebase is configured.
After Firebase and Supabase setup, launch with:

```powershell
flutter run --dart-define-from-file=supabase_config.json --dart-define=ENABLE_PUSH_NOTIFICATIONS=true
```

Sign in on a physical Android/iOS device, allow notifications, and confirm that
the `student_push_tokens` table receives a token for that student. Then insert
or generate a notification row for that student. FCM displays notification
payloads while the app is backgrounded; Android foreground messages use a local
high-priority notification. iOS foreground presentation is enabled through
Firebase Messaging.

The app must be opened once to register with FCM. Android emulators need a
Google Play image. iOS push testing requires APNs setup and a physical device.
