# Takes a player out: every token stops working, they leave every list, their
# postings come down and their open challenges are called off (User#suspend!).
# Signing in again answers "suspended" — only to the holder of the number.
class Avo::Actions::SuspendUser < Avo::BaseAction
  self.name = "Заблокировать игрока"
  self.message = "Игрок не сможет войти, пропадёт из рейтинга и поиска; его заявки снимутся, незавершённые вызовы отменятся."
  self.confirm_button_label = "Заблокировать"

  def fields
    field :reason, as: :textarea, name: "Причина (видна только в админке)"
  end

  def handle(query:, fields:, **)
    done = query.count { |user| user.suspend!(fields[:reason]) }
    succeed "Заблокировано: #{done}"
  end
end
