# Russian has four plural forms and Kazakh two; Rails' own I18n knows only
# "one" and "other". The site's strings come from the app's bundle
# (scripts/build-i18n.mjs), which has i18next's forms, so the backend learns
# the rules in config/locales/plurals.rb: 1 матч, 2 матча, 5 матчей.
require "i18n/backend/pluralization"
I18n::Backend::Simple.include(I18n::Backend::Pluralization)
