# Normally a season closes on its own. This is for closing one early.
class Avo::Actions::FinishLeagueSeason < Avo::BaseAction
  self.name = "Завершить сезон сейчас"
  self.message = "Несыгранные пары закроются, места зафиксируются по таблице, игроки получат итоговое место. Обычно сезон закрывается сам через 72 часа после последнего дня."
  self.confirm_button_label = "Завершить"

  def handle(query:, **)
    done = query.count { |season| season.finish!(force: true) }
    succeed "Завершено: #{done}"
  end
end
