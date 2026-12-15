# Plural rules for I18n::Backend::Pluralization (config/initializers/i18n_plurals.rb),
# the same as i18next's in the app. A locale file, not the initializer: Rails
# reloads the locale files after the initializers run.
ru_rule = lambda do |n|
  next :other unless n.is_a?(Integer)

  mod10 = n % 10
  mod100 = n % 100
  if mod10 == 1 && mod100 != 11 then :one
  elsif (2..4).cover?(mod10) && !(12..14).cover?(mod100) then :few
  else :many
  end
end
one_other = ->(n) { n == 1 ? :one : :other }

{
  ru: { i18n: { plural: { keys: %i[one few many other], rule: ru_rule } } },
  kk: { i18n: { plural: { keys: %i[one other], rule: one_other } } },
  en: { i18n: { plural: { keys: %i[one other], rule: one_other } } }
}
