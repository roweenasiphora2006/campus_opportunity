# Campus Opportunities

Campus Opportunities is a student app for discovering campus events, forming teams, chatting, and receiving push notifications. The repository also contains the email and NLP service that reads opportunity announcements and writes validated drafts to Supabase.

## Project layout

| Path | Purpose |
| --- | --- |
| `lib/`, `android/`, `ios/`, `web/`, and other platform folders | Flutter student application |
| `services/email_nlp/` | Gmail reader, attachment extraction, NLP classification, validation, and Supabase handoff |
| `supabase/functions/` | Supabase Edge Functions, including push delivery |
| `supabase/migrations/` | Database schema and behavior changes |
| `assets/` | App assets |

The data flow is: Gmail announcement → email/NLP service → validated draft opportunity in Supabase → authorized publication → Flutter app. Publishing an opportunity creates notifications for students who have registered a device. The app reads opportunities and provides team matching, direct chat, and attachment access.

## Run the Flutter app

Install Flutter and dependencies, then run from this repository root:

```powershell
flutter pub get
flutter run -d <device-id> --dart-define-from-file=supabase_config.json
```

For Android push notifications, use a physical device with notification permission enabled:

```powershell
flutter run -d <device-id> --dart-define-from-file=supabase_config.json --dart-define=ENABLE_PUSH_NOTIFICATIONS=true
```

See [`supabase/README.md`](supabase/README.md) for Firebase and Supabase push setup.

## Run the email/NLP service

The service has its own setup guide at [`services/email_nlp/README.md`](services/email_nlp/README.md). From PowerShell:

```powershell
Set-Location services/email_nlp
python -m venv .venv
. .\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
```

Fill in the required local Gmail and model settings in `.env`. For Supabase writes, use the server-side secret key only in this local environment or a secret manager. Preview processing before sending data:

```powershell
python main.py run --max 10 --dry-run
```

The NLP guide explains Gmail OAuth, provider configuration, commands, output, and storage behavior. The service creates draft opportunities; publication is a separate authorized action.

## Supabase

Database changes are stored in `supabase/migrations/`. Apply migrations to a new Supabase project in order, then deploy Edge Functions and configure their secrets as described in [`supabase/README.md`](supabase/README.md).

## Secrets and generated files

Keep `.env`, Gmail OAuth credentials and tokens, Firebase service-account keys, local databases, generated output, and downloaded email attachments out of Git. Use `.env.example` files as templates. Flutter's `google-services.json` contains Android client configuration; never add a Firebase service-account private key to the app or repository.
