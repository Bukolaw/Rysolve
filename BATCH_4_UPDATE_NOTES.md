# Rysolve batch update notes

## Changes in this batch

- Paywall now displays Terms of Service and Privacy Policy links and clearer subscription renewal/cancellation messaging.
- Added a `terms-of-service.html` file to the project root. Publish it at the repository URL used by the paywall (`https://github.com/Bukolaw/Rysolve/blob/main/terms-of-service.html`) before release. Confirm the public links open correctly from a non-logged-in browser.
- AI plan revision now counts overdue and unfinished tasks, passes those counts and current progress context to the planning function, and explicitly instructs the model to redistribute remaining work realistically while preserving completed tasks and the goal deadline.
- Weekly email preference was already connected in this project through `WeeklyReportEmailTile` and the `getWeeklyReportEmailPreference` / `setWeeklyReportEmailPreference` callable functions; it was retained.

## Checks not completed in this environment

- Flutter and Dart SDKs are not installed here, so `flutter analyze`, `flutter test`, and an app build could not be run.
- TypeScript compilation was attempted with `npx tsc --noEmit` but could not complete because the Functions dependencies were not installed. `npm ci` timed out in this environment. Run `npm ci` and `npm run build` in the `functions` directory on your development machine.
- No live Firebase deployment, RevenueCat/store purchase test, or end-to-end account-deletion test was performed.

## Before release

1. Ensure `terms-of-service.html` and `privacy-policy.html` are committed and publicly accessible at the URLs linked from the paywall.
2. In `functions/`, run `npm ci` then `npm run build`.
3. In the Flutter project root, run `flutter pub get`, `flutter analyze`, `flutter test`, and build for Android/iOS.
4. Test AI plan revision with overdue, completed, and future-dated tasks; inspect the resulting schedule before relying on it.
5. Test purchase, restore, renewal disclosures, and subscription management on sandbox store accounts.
6. Test account deletion with a disposable account, confirming Firestore subcollections, local account-owned rows, guest data, and subscriptions are handled as documented.
