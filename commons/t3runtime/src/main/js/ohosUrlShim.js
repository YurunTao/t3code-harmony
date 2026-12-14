import ohosUrl from "@ohos.url";

/**
 * Web-compatible URL wrapper over HarmonyOS `@ohos.url`.
 * Uses API 9+ `URL.parseURL` when available, guarantees `.searchParams` aliases `.params`,
 * exposes ES2024 `URL.parse`, and preserves `instanceof URL` via prototype sharing.
 */
function OhosCompatibleURL(input, base) {
  const raw = String(input);
  const instance =
    typeof ohosUrl.URL.parseURL === "function"
      ? base !== undefined
        ? ohosUrl.URL.parseURL(raw, base)
        : ohosUrl.URL.parseURL(raw)
      : base !== undefined
        ? new ohosUrl.URL(raw, base)
        : new ohosUrl.URL(raw);
  if (instance.searchParams === undefined && instance.params !== undefined) {
    Object.defineProperty(instance, "searchParams", {
      value: instance.params,
      configurable: true,
      enumerable: true,
    });
  }
  return instance;
}

OhosCompatibleURL.parse = (input, base) => {
  try {
    return new OhosCompatibleURL(input, base);
  } catch {
    return null;
  }
};

OhosCompatibleURL.canParse = (input, base) => OhosCompatibleURL.parse(input, base) !== null;

OhosCompatibleURL.prototype = ohosUrl.URL.prototype;

const OhosCompatibleURLSearchParams = ohosUrl.URLParams ?? ohosUrl.URLSearchParams;

export const OHOS_URL_PROVIDERS = {
  URL: OhosCompatibleURL,
  URLSearchParams: OhosCompatibleURLSearchParams,
};
