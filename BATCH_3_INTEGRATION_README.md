# Rysolve Batch 3 integration

This source tree combines the supplied Rysolve project snapshot with the Account Data Isolation patch and AI Batch 2, then adds the Batch 3 subscription/reporting integration.

## Included in this integration

- RevenueCat Flutter service and paywall retained and initialized at app startup.
- RevenueCat identity linked to Firebase Auth UID; server-side entitlement verification added for AI endpoints.
- Premium-only server checks for AI plan generation, AI chat and AI conversation retrieval.
- AI plan generation is paywalled from the goal-creation flow; local goal tracking remains available.
- Goal/task progress snapshots are synced to the signed-in user's private Firestore report context after goal changes.
- Scheduled AI coaching report generation every Sunday at 18:00 in `Europe/London`.
- Reports stored in `users/{uid}/rysolveWeeklyReports` and shown in the app.
- Weekly email reports enabled by default after server-side Premium verification, with a Settings toggle and a one-click unsubscribe link.
- Report generation skips accounts without enough goal/task activity.
- Existing AI uses OpenAI Responses API with `store: false`.

## Required configuration before testing/deployment

1. Run `flutter pub get` after opening the project. This integration adds `firebase_auth` and `cloud_functions` to `pubspec.yaml`; the lockfile has intentionally not been regenerated here.
2. Set build-time public RevenueCat SDK keys:
   - `REVENUECAT_IOS_API_KEY`
   - `REVENUECAT_ANDROID_API_KEY`
   Pass them using the Flutter `--dart-define` flags when building. These are public SDK keys, not RevenueCat secret keys.
3. In RevenueCat, configure the entitlement identifier exactly as `rysolve_premium`, attach the real App Store and Google Play subscription products, and configure a Current Offering. Do not use Test Store products for production.
4. Set Firebase Functions secrets:
   - `OPENAI_API_KEY`
   - `REVENUECAT_SECRET_API_KEY` (RevenueCat server-side secret API key; never put this in Flutter)
   - `RESEND_API_KEY`
5. Set the Firebase Functions parameter `REPORT_FROM_EMAIL` to a verified sender on the Resend account/domain. The placeholder default is deliberately not a valid production sender.
6. Ensure the Firebase project is on the Blaze plan and Cloud Scheduler is enabled. Scheduled Functions require billing. Configure Firebase App Check before public release.
7. Ensure Firebase Authentication email addresses are verified and the app's privacy notice explains that goal summaries are processed to generate weekly coaching reports and sent by email when enabled.
8. Deploy Functions only after review and testing: `firebase deploy --only functions`.

## Important implementation notes

- The scheduled report service reads the latest goal/task snapshot synced by the app. It cannot infer local SQLite changes while a device is offline; the next successful sync refreshes the snapshot.
- The email is sent to the Firebase Auth account email. If a user changes their email, Firebase Auth must be updated and verified.
- Email delivery depends on a verified Resend sender/domain and configured API key.
- RevenueCat's server verification uses its subscriber endpoint and the Firebase UID as the RevenueCat App User ID. Keep this identity mapping consistent in RevenueCat and test account linking/restoration before release.
- The email unsubscribe endpoint is a public HTTPS function protected by a random per-user token stored in Firestore. The in-app Settings switch uses authenticated callable functions.
- This integration has NOT been Flutter-analyzed, TypeScript-compiled, device-tested, built, or deployed. No build or deployment was run, per the agreed restriction. Treat it as an integration candidate requiring a consolidated validation pass before release.
- The supplied project archive contains platform-generated and dependency folders; this exported project omits generated caches (`ios/Pods`, `functions/node_modules`, `.dart_tool`, build outputs and `.git`). Recreate dependencies locally using the normal Flutter/npm commands.
