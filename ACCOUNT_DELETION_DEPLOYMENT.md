# Rysolve account deletion implementation

## Changes included

- Adds a Settings > Delete Account action for signed-in users.
- Requires the user to confirm with their email/password credentials.
- Calls the `deleteRysolveAccount` callable Cloud Function in `europe-west2`.
- The callable requires a Firebase authentication timestamp no older than five minutes, recursively deletes `users/{uid}` and all nested Firestore collections, removes `rysolveAiRateLimits/{uid}`, then deletes the Firebase Authentication user.
- Deletes only the matching Firebase UID's local SQLite rows from `goal_tasks`, `milestones`, `goals`, `events` and `habits` in a transaction.
- Retains the stable guest ID, guest-owned records and device settings, then switches the app to guest mode.
- Adds `delete-account.html` as the external deletion-request page source.

## Deploy Cloud Functions

From the project root:

```bash
cd functions
npm ci
npm run build
cd ..
firebase deploy --only functions:deleteRysolveAccount
```

The deployed function uses the existing Firebase project configured in `.firebaserc`. Confirm the Firebase CLI is logged into the correct project before deployment:

```bash
firebase use
```

## Publish the external deletion page

Publish `delete-account.html` at a stable public HTTPS URL (for example, alongside the existing privacy-policy page on the Rysolve website/GitHub Pages). Add that exact URL to the Google Play Console account-deletion URL field. Do not submit the local file path as the URL.

## Important subscription note

Deleting a Rysolve account does not cancel auto-renewing subscriptions managed by Apple App Store or Google Play. The app tells users to cancel separately in the store.

## Verification still required

This source package has not been built with Flutter or TypeScript in this environment because the project dependencies/toolchains are not installed here. Before release:

1. Run `flutter pub get` and `flutter analyze` from the project root.
2. Run `npm ci && npm run build` in `functions/`.
3. Deploy the callable function to the intended Firebase project.
4. Test with a disposable test account that has Firestore documents and nested subcollections, plus a separate guest profile. Confirm only the test account's records disappear.
5. Test wrong-password, stale-login, offline and function-failure paths.
6. Confirm the external deletion URL is publicly accessible and enter it in Play Console.
