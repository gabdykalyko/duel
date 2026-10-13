class Avo::Actions::StartLeagueSeason < Avo::BaseAction
  self.name = "Запустить сезон"
  self.message = "Каждой паре в дивизионе создастся игра, игроки получат уведомление. Запись закроется, отменить запуск нельзя."
  self.confirm_button_label = "Запустить"

  def handle(query:, **)
    query.each(&:start!)
    succeed "Сезон запущен"
  rescue League::Season::NotReady => e
    error "Нельзя: #{e.message}"
  end
end
