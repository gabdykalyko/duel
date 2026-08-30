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
      leaderboard: { title: "Leaderboard", empty: "No players yet", matches: "matches", filter_city: "City", filter_level: "Level", any_level: "Any" },
      me: {
        logout: "Log out",
        ratings: "Ratings",
        no_ratings: "No matches yet",
        edit: "Edit profile",
        save: "Save",
        cancel: "Cancel",
        upload_photo: "Upload photo",
        remove_photo: "Remove photo",
        bio: "Bio",
        district: "District",
        phone: "Phone",
        language: "Language",
      },
      privacy: {
        title: "Privacy",
        show_in_leaderboard: "Show me in the leaderboard",
        show_full_name: "Show my full name",
        show_phone_to_opponents: "Share my phone with opponents",
        show_city: "Show my city",
        show_district: "Show my district",
      },
      matches: {
        rating_capped: "Ratings unchanged — the two of you are more than {{cap}} points apart",
        invalid_score: "Enter at least one set as two whole numbers",
      },
      levels: { beginner: "Beginner", intermediate: "Intermediate", advanced: "Advanced", pro: "Pro" },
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
      leaderboard: { title: "Рейтинг", empty: "Пока нет игроков", matches: "матчей", filter_city: "Город", filter_level: "Уровень", any_level: "Любой" },
      me: {
        logout: "Выйти",
        ratings: "Рейтинги",
        no_ratings: "Пока нет матчей",
        edit: "Редактировать",
        save: "Сохранить",
        cancel: "Отмена",
        upload_photo: "Загрузить фото",
        remove_photo: "Удалить фото",
        bio: "О себе",
        district: "Район",
        phone: "Телефон",
        language: "Язык",
      },
      privacy: {
        title: "Приватность",
        show_in_leaderboard: "Показывать меня в рейтинге",
        show_full_name: "Показывать полное имя",
        show_phone_to_opponents: "Делиться телефоном с соперниками",
        show_city: "Показывать город",
        show_district: "Показывать район",
      },
      matches: {
        rating_capped: "Рейтинг не изменился — разрыв между вами больше {{cap}} очков",
        invalid_score: "Укажите счёт хотя бы одного сета целыми числами",
      },
      levels: { beginner: "Начинающий", intermediate: "Средний", advanced: "Продвинутый", pro: "Профи" },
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
      leaderboard: { title: "Рейтинг", empty: "Әлі ойыншы жоқ", matches: "матчтар", filter_city: "Қала", filter_level: "Деңгей", any_level: "Барлығы" },
      me: {
        logout: "Шығу",
        ratings: "Рейтингтер",
        no_ratings: "Әлі матч жоқ",
        edit: "Өңдеу",
        save: "Сақтау",
        cancel: "Болдырмау",
        upload_photo: "Сурет жүктеу",
        remove_photo: "Суретті жою",
        bio: "Өзі туралы",
        district: "Аудан",
        phone: "Телефон",
        language: "Тіл",
      },
      privacy: {
        title: "Құпиялық",
        show_in_leaderboard: "Мені рейтингте көрсету",
        show_full_name: "Толық атымды көрсету",
        show_phone_to_opponents: "Қарсыластарға телефонды беру",
        show_city: "Қаланы көрсету",
        show_district: "Ауданды көрсету",
      },
      matches: {
        rating_capped: "Рейтинг өзгерген жоқ — араларыңдағы айырма {{cap}} ұпайдан асады",
        invalid_score: "Кемінде бір сеттің есебін бүтін сандармен енгізіңіз",
      },
      levels: { beginner: "Бастаушы", intermediate: "Орташа", advanced: "Тәжірибелі", pro: "Кәсіби" },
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
