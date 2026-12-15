# A player's conversations with what the list shows: the other player, the
# unread count, the last message, whether they may write. GET /conversations
# and the site's /chat. One query for every unread count and one for every
# preview, instead of a pair per conversation.
class Inbox
  Row = Struct.new(:conversation, :other, :unread, :last_message, :can_send, :support, keyword_init: true)

  attr_reader :conversations, :blocked_ids

  def initialize(user, status: nil)
    @user = user
    convos = user.conversations.includes(user1: { photo_attachment: :blob }, user2: { photo_attachment: :blob })
    convos = convos.where(status: status) if status.present?
    @conversations = convos.to_a
    @blocked_ids = user.hidden_user_ids
  end

  def unread = @unread ||= Message.where(conversation_id: ids, read_at: nil).where.not(sender_id: @user.id).group(:conversation_id).count

  # DISTINCT ON is Postgres-only, which this app already is.
  def previews
    @previews ||= Message.where(conversation_id: ids)
                         .select("DISTINCT ON (conversation_id) messages.*")
                         .order(:conversation_id, created_at: :desc)
                         .index_by(&:conversation_id)
  end

  def support_id
    return @support_id if defined?(@support_id)

    @support_id = User.support_contact&.id
  end

  def rows
    @rows ||= conversations.map do |c|
      other = c.other_user(@user)
      Row.new(conversation: c, other: other, unread: unread.fetch(c.id, 0), last_message: previews[c.id],
              can_send: c.can_send_message?(@user, blocked_ids: blocked_ids, has_messages: previews.key?(c.id)),
              support: other.id == support_id)
    end
  end

  private

  def ids = conversations.map(&:id)
end
