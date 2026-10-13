class Avo::Actions::SendAnnouncement < Avo::BaseAction
  self.name = "Отправить"
  self.message = "Уведомление уйдёт всем игрокам (или всем в выбранном городе) на их языке. Отменить нельзя; следующая новость — не раньше чем через неделю."
  self.confirm_button_label = "Отправить"

  def handle(query:, **)
    query.each(&:send!)
    succeed "Отправляется — число получателей появится через минуту"
  rescue Announcement::AlreadySent
    error "Эта новость уже отправлена"
  rescue Announcement::TooSoon
    error "С прошлой новости прошло меньше недели"
  end
end
