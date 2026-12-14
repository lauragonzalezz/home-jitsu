class Chatroom < ApplicationRecord
  # The members are now user_a/user_b. The name column is kept until the next
  # release drops it, so ignore it to make sure nothing still reads it.
  self.ignored_columns += [ "name" ]

  # A one-to-one conversation. Members are stored ordered (user_a_id <
  # user_b_id) so a pair has exactly one room, enforced by a unique index and a
  # check constraint.
  belongs_to :user_a, class_name: "User"
  belongs_to :user_b, class_name: "User"
  has_many :messages
  has_many :chatroom_reads, dependent: :destroy

  before_validation :order_members
  validates :user_b_id, uniqueness: { scope: :user_a_id }
  validate :members_are_different

  scope :for_user, ->(user) { where(user_a: user).or(where(user_b: user)) }

  def self.between(user1, user2)
    low, high = [ user1.id, user2.id ].sort
    find_by(user_a_id: low, user_b_id: high)
  end

  def members
    [ user_a, user_b ]
  end

  def member?(user)
    user.present? && [ user_a_id, user_b_id ].include?(user.id)
  end

  def other_user(user)
    user.id == user_a_id ? user_b : user_a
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

  private

  def order_members
    return unless user_a_id && user_b_id && user_a_id > user_b_id

    self.user_a, self.user_b = user_b, user_a
  end

  def members_are_different
    errors.add(:user_b, "can't be the same user") if user_a_id.present? && user_a_id == user_b_id
  end
end
