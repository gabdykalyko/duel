class Avo::Actions::SeedLadderByRating < Avo::BaseAction
  self.name = "Расставить по рейтингу"
  self.message = "Все, кто на лестнице, встанут по рейтингу: сильнейший наверху. Места, завоёванные вызовами, при этом пропадут."
  self.confirm_button_label = "Расставить"

  def handle(query:, **)
    query.each(&:seed_by_rating!)
    succeed "Готово"
  end
end
