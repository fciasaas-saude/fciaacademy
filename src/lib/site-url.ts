const DEFAULT_SITE_URL = "https://fciaacademy.vercel.app";

/**
 * Returns the canonical public base URL for FCIA Academy without a trailing slash.
 * Prefers server `PUBLIC_SITE_URL`, then Vite `VITE_PUBLIC_SITE_URL`, falling back
 * to the official Vercel production URL.
 */
export function getPublicSiteUrl(): string {
  const fromProcess =
    typeof process !== "undefined"
      ? process.env?.PUBLIC_SITE_URL || process.env?.VITE_PUBLIC_SITE_URL
      : undefined;
  const fromVite =
    typeof import.meta !== "undefined"
      ? (import.meta as { env?: Record<string, string | undefined> }).env?.VITE_PUBLIC_SITE_URL
      : undefined;
  const raw = (fromProcess || fromVite || DEFAULT_SITE_URL).trim();
  return raw.replace(/\/+$/, "");
}

export function getPublicSiteHost(): string {
  try {
    return new URL(getPublicSiteUrl()).host;
  } catch {
    return "fciaacademy.vercel.app";
  }
}
