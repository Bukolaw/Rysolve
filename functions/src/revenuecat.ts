
import {defineSecret} from "firebase-functions/params";
import {HttpsError} from "firebase-functions/v2/https";

export const revenueCatSecret = defineSecret("REVENUECAT_SECRET_API_KEY");

/**
 * Checks whether a RevenueCat subscriber has an active
 * Rysolve Premium entitlement.
 */
export async function hasPremium(uid: string): Promise<boolean> {
  const key = revenueCatSecret.value();

  if (!key) {
    throw new HttpsError(
      "failed-precondition",
      "RevenueCat server verification is not configured."
    );
  }

  const response = await fetch(
    `https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(uid)}`,
    {
      headers: {
        Authorization: `Bearer ${key}`,
        Accept: "application/json",
      },
    }
  );

  if (!response.ok) {
    console.error(
      "RevenueCat subscriber lookup failed:",
      response.status,
      await response.text()
    );
    return false;
  }

  const payload = await response.json() as {
    subscriber?: {
      entitlements?: Record<
        string,
        {expires_date?: string | null}
      >;
    };
  };

  const entitlement =
    payload.subscriber?.entitlements?.["rysolve_premium"];

  return !!entitlement &&
    (
      !entitlement.expires_date ||
      new Date(entitlement.expires_date).getTime() > Date.now()
    );
}
