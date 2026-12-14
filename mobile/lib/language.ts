// The language the app starts in before anyone has signed in. On a phone,
// Russian (the default) until the profile says otherwise; the web build also
// listens to the link and the browser (language.web.ts).
export type AppLanguage = "ru" | "kk" | "en"

export function initialLanguage(): AppLanguage {
  return "ru"
}

export function rememberLanguage(_lng: AppLanguage) {}
