class ChatroomRead < ApplicationRecord
  belongs_to :chatroom
  belongs_to :user
  # The last message the user had seen in this room. Null until they read one.
  belongs_to :last_read_message, class_name: "Message", optional: true
end
