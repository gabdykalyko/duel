class Avo::Actions::SplitLeagueSeason < Avo::BaseAction
  self.name = "Разбить на дивизионы"
  self.message = "Игроки сортируются по рейтингу и делятся на группы как можно ровнее. Можно повторять до запуска; ручные правки дивизионов при этом сбросятся."
  self.confirm_button_label = "Разбить"

  def handle(query:, **)
    query.each(&:split!)
    succeed "Готово: проверьте дивизионы и запустите сезон"
  rescue League::Season::NotReady => e
    error "Нельзя: #{e.message}"
  end
end
