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

  # Notify the other participant(s) live. The payload lights the footer Messages
  # badge (unless they already have this room open, see notifications_controller)
  # and carries the conversation card rendered from the recipient's perspective,
  # so the my_messages list updates in place instead of waiting for a reload.
  def broadcast_messages_badge
    recipients = @message.joined_users.reject { |user| user == current_user }
    recipients.each do |recipient|
      NotificationsChannel.broadcast_to(
        recipient,
        badge: "messages",
        chatroom_id: @chatroom.id,
        card: render_to_string(partial: "chatrooms/chat", locals: { chat: @chatroom, user: recipient })
      )
    end
  end
end
