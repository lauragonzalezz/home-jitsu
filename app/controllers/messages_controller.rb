class MessagesController < ApplicationController
  def create
    @chatroom = Chatroom.find(params[:chatroom_id])
    @message = Message.new(message_params)
    @message.chatroom = @chatroom
    @message.user = current_user
    authorize @message
    if @message.save
      ChatroomChannel.broadcast_to(
        @chatroom,
        message: render_to_string(partial: "message", locals: { message: @message }),
        sender_id: @message.user.id
      )
      # Sending counts as reading: advance my marker to my own message so any
      # earlier unread in this room clears.
      @chatroom.mark_read_for(current_user)
      broadcast_messages_badge
      head :ok
    else
      @messages = @chatroom.messages.order("messages.created_at asc")
      render "chatrooms/show", status: :unprocessable_entity
    end
  end

  private

  def message_params
    params.require(:message).permit(:content)
  end

  # Light the footer Messages badge live for the other participant(s). The
  # payload carries the chatroom id so a recipient who already has this room
  # open can ignore it (they are reading the message, not missing it).
  def broadcast_messages_badge
    recipients = @message.joined_users.reject { |user| user == current_user }
    recipients.each do |recipient|
      NotificationsChannel.broadcast_to(recipient, badge: "messages", chatroom_id: @chatroom.id)
    end
  end
end
