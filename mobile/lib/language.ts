// The language the app starts in before anyone has signed in: Russian (the
// default) until the profile says otherwise.
export type AppLanguage = "ru" | "kk" | "en"

export function initialLanguage(): AppLanguage {
  return "ru"
}

export function rememberLanguage(_lng: AppLanguage) {}
