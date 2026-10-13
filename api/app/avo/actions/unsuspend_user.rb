# Lets a suspended player back in. What the suspension called off stays off.
class Avo::Actions::UnsuspendUser < Avo::BaseAction
  self.name = "Снять блокировку"
  self.confirm_button_label = "Снять"

  def handle(query:, **)
    query.each(&:unsuspend!)
    succeed "Блокировка снята"
  end
end
