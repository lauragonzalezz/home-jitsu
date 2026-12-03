class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  BELTS = [ "White", "Blue", "Purple", "Brown", "Black", "None" ].freeze
  GENDERS = [ "Male", "Female", "Other" ].freeze
  TRAINING_STYLES = [ "Gi", "No-gi", "Both" ].freeze

  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable
  validates :first_name, presence: true
  validates :last_name, presence: true
  validates :weight, presence: true
  validates :weight, length: { in: 2..4 }
  validates :weight, comparison: { greater_than: 0 }
  validates :height, presence: true
  validates :height, length: { in: 2..4 }
  validates :height, comparison: { greater_than: 0 }
  validates :belt, inclusion: { in: BELTS }
  validates :years_of_experience, comparison: { greater_than_or_equal_to: 0 }
  validates :address, presence: true
  validates :gender, presence: true
  validates :gender, inclusion: { in: GENDERS }
  validates :training_style, presence: true
  validates :training_style, inclusion: { in: TRAINING_STYLES }

  has_many :written_reviews, class_name: "Review", foreign_key: "writer_id"
  has_many :reviews, class_name: "Review", foreign_key: "user_id"
  has_many :requested_partners, class_name: "Partner", foreign_key: "requester_id"
  has_many :partners, class_name: "Partner", foreign_key: "requestee_id"
  has_many :hosted_events, class_name: "Event", foreign_key: "host_id"
  has_many :events, class_name: "Guest", foreign_key: "guest_id"
  has_one_attached :photo

  geocoded_by :address
  # Geocode only when the address changed and the form didn't already supply
  # coordinates (the autocomplete fills them in; typing by hand clears them).
  after_validation :geocode, if: -> { will_save_change_to_address? && (latitude.blank? || longitude.blank?) }

  def distance_to(geolocation)
    Geocoder::Calculations.distance_between(geolocation, [ latitude, longitude ])
  end

  # Belt rank for sorting: white (lowest) to black (highest). "None" is
  # unranked, so return nil and let the caller sort those last.
  def belt_rank
    BELTS.index(belt) unless belt == "None"
  end

  def partnerships
    requested_partners + partners
  end

  def friends
    list = partnerships.map do |p|
      other_user = p.users.find { |u| u.id != id }
      other_user
    end
    list.compact.uniq
  end
  has_many :messages
  has_many :chatroom_reads, dependent: :destroy
  has_many :notifications, as: :recipient, dependent: :destroy, class_name: "Noticed::Notification"

  # The notifications center shows every unread notification. Chat unread is
  # tracked separately in chatroom_reads (see #unread_messages?), not here.
  def unread_notifications
    notifications.unread
  end

  # Rooms this user is in. Membership is encoded in the room name (see
  # ChatroomPolicy), so match on the id surrounded by underscores.
  def chatrooms
    Chatroom.where("name LIKE ?", "%_#{id}_%")
  end

  # Powers the footer Messages badge: true when any of the user's rooms holds a
  # message from the other participant that is newer than the user's read marker
  # (a null marker means nothing read yet, so every incoming message counts).
  def unread_messages?
    Message
      .where(chatroom_id: chatrooms.select(:id))
      .where.not(user_id: id)
      .where(
        "messages.id > COALESCE(" \
        "(SELECT last_read_message_id FROM chatroom_reads " \
        "WHERE chatroom_reads.chatroom_id = messages.chatroom_id " \
        "AND chatroom_reads.user_id = ?), 0)", id
      )
      .exists?
  end
end
