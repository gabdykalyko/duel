# The cities a player can say they are in.
#
# A typed field gave us "Алматы", "алматы" and "Алма-Ата" for one place, which
# the leaderboard filter can never reconcile. One list, served to both clients,
# so neither can drift.
#
# Stored as written here — the canonical value the filter compares against.
# Almaty is first because that is where the product launches; the rest are here
# so somebody elsewhere can register honestly rather than mistyping Almaty.
module Cities
  ALL = [
    "Алматы", "Астана", "Шымкент", "Караганда", "Актобе", "Тараз",
    "Павлодар", "Усть-Каменогорск", "Семей", "Атырау", "Костанай",
    "Кызылорда", "Уральск", "Петропавловск", "Актау", "Темиртау",
    "Туркестан", "Кокшетау", "Талдыкорган", "Экибастуз"
  ].freeze

  DEFAULT = ALL.first

  module_function

  def valid?(name)
    ALL.include?(name.to_s)
  end
end
