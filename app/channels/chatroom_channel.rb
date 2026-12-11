class ChatroomChannel < ApplicationCable::Channel
  # Only the room's participants may listen to it. Channels don't go through
  # Pundit's controller hooks, so ask the chatroom policy directly.
  def subscribed
    chatroom = Chatroom.find_by(id: params[:id])
    return reject unless chatroom && ChatroomPolicy.new(current_user, chatroom).show?

    stream_for chatroom
  end

  def unsubscribed
    stop_all_streams
  end
end
