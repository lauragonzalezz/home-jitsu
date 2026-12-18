class Guest < ApplicationRecord
  belongs_to :event
  belongs_to :guest, class_name: "User"
  STATUS = [ "Pending", "Accept", "Reject", "Invited" ]

  scope :accepted, -> { where(status: "Accept") }
  scope :pending,  -> { where(status: "Pending") }
  scope :invited,  -> { where(status: "Invited") }

  validates :event_id, presence: true
  validates :guest_id, presence: true
  validates :status, inclusion: { in: STATUS }
end
