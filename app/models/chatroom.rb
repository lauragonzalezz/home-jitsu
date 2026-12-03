class Chatroom < ApplicationRecord
  has_many :messages
  has_many :chatroom_reads, dependent: :destroy

  def other_user(current_user)
    room = self.name
    ids = room.scan(/\d+/).map(&:to_i)
    other_id = ids.select { |id| id != current_user.id }
    user = User.find(other_id[0])
    user
  end

  # Messages from the other participant that the user has not seen yet: everything
  # newer than their read marker. Ids are monotonic, so "newer" is just a greater
  # id, with no clock/same-second ambiguity. A user's own messages never count.
  def unread_messages_for(user)
    last_read_id = chatroom_reads.where(user: user).pick(:last_read_message_id) || 0
    messages.where.not(user_id: user.id).where("messages.id > ?", last_read_id)
  end

  # The oldest unread message: where the "New messages" divider goes on open.
  def first_unread_message_for(user)
    unread_messages_for(user).order(:id).first
  end

  # Move the user's read marker to the latest message in the room (one upsert,
  # no per-message writes). No-op for an empty room.
  def mark_read_for(user)
    latest = messages.order(:id).last
    return if latest.nil?

    read = chatroom_reads.find_or_initialize_by(user_id: user.id)
    read.update!(last_read_message_id: latest.id)
  end
end
