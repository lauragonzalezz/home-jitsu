class ChatroomsController < ApplicationController
  def show
    @chatroom = Chatroom.find(params[:id])
    authorize @chatroom
    @messages = @chatroom.messages.order("messages.created_at asc")
    @message = Message.new
    # Read the boundary before marking the room read, so the "New messages"
    # divider lands on the first message this user hadn't seen.
    @first_unread_message_id = @chatroom.first_unread_message_for(current_user)&.id
    @chatroom.mark_read_for(current_user)
    set_notifications_to_read
  end

  def create
    @chatroom = Chatroom.new(chatroom_params)
    authorize @chatroom
    @chatroom.save
    redirect_to chatroom_path(@chatroom)
  end

  def my_messages
    @chatrooms = Chatroom.where("name LIKE ?", "%_#{current_user.id}_%").includes(:messages).order("messages.created_at DESC")
    authorize @chatrooms
  end

  private

  def chatroom_params
    params.permit(:name)
  end

  def set_notifications_to_read
    notifications = @chatroom.notifications_as_chatroom.where(recipient: current_user).unread
    notifications.update_all(read_at: Time.zone.now)
  end
end
