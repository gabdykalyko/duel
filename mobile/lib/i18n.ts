import i18n from "i18next"
import { initReactI18next } from "react-i18next"

const resources = {
  en: {
    translation: {
      app_name: "Duel",
      tabs: { leaderboard: "Players", chat: "Chats", me: "Me" },
      auth: {
        email: "Email", password: "Password", first_name: "First name", last_name: "Last name", city: "City",
        login_title: "Log in", signup_title: "Sign up",
        login_cta: "Log in", signup_cta: "Create account",
        no_account: "No account? Sign up", have_account: "Have an account? Log in",
        wrong_credentials: "Email or password is wrong",
      },
      leaderboard: { title: "Leaderboard", empty: "No players yet", matches: "matches" },
      me: { logout: "Log out", ratings: "Ratings", no_ratings: "No matches yet" },
      common: { loading: "Loading...", error: "Something went wrong" },
    },
  },
  ru: {
    translation: {
      app_name: "Duel",
      tabs: { leaderboard: "Игроки", chat: "Чаты", me: "Я" },
      auth: {
        email: "Email", password: "Пароль", first_name: "Имя", last_name: "Фамилия", city: "Город",
        login_title: "Вход", signup_title: "Регистрация",
        login_cta: "Войти", signup_cta: "Создать аккаунт",
        no_account: "Нет аккаунта? Регистрация", have_account: "Уже есть аккаунт? Войти",
        wrong_credentials: "Неверный email или пароль",
      },
      leaderboard: { title: "Рейтинг", empty: "Пока нет игроков", matches: "матчей" },
      me: { logout: "Выйти", ratings: "Рейтинги", no_ratings: "Пока нет матчей" },
      common: { loading: "Загрузка...", error: "Что-то пошло не так" },
    },
  },
  kk: {
    translation: {
      app_name: "Duel",
      tabs: { leaderboard: "Ойыншылар", chat: "Чаттар", me: "Мен" },
      auth: {
        email: "Email", password: "Құпия сөз", first_name: "Аты", last_name: "Тегі", city: "Қала",
        login_title: "Кіру", signup_title: "Тіркелу",
        login_cta: "Кіру", signup_cta: "Аккаунт жасау",
        no_account: "Аккаунт жоқ па? Тіркелу", have_account: "Аккаунтыңыз бар ма? Кіру",
        wrong_credentials: "Email немесе құпия сөз дұрыс емес",
      },
      leaderboard: { title: "Рейтинг", empty: "Әлі ойыншы жоқ", matches: "матчтар" },
      me: { logout: "Шығу", ratings: "Рейтингтер", no_ratings: "Әлі матч жоқ" },
      common: { loading: "Жүктелуде...", error: "Қате орын алды" },
    },
  },
}

i18n.use(initReactI18next).init({
  resources,
  lng: "ru",
  fallbackLng: "ru",
  supportedLngs: ["ru", "kk", "en"],
  interpolation: { escapeValue: false },
})

export default i18n
