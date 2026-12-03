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
  end

  def create
    @chatroom = Chatroom.new(chatroom_params)
    authorize @chatroom
    @chatroom.save
    redirect_to chatroom_path(@chatroom)
  end

  # Advance the user's read marker without rendering the room. Called from the
  # open chat when a live message arrives, so unread stays accurate (the badge
  # and conversation dots clear) while the user is already looking at it.
  def read
    @chatroom = Chatroom.find(params[:id])
    authorize @chatroom, :show?
    @chatroom.mark_read_for(current_user)
    head :ok
  end

  def my_messages
    @chatrooms = current_user.chatrooms.includes(:messages).order("messages.created_at DESC")
    authorize @chatrooms
  end

  private

  def chatroom_params
    params.permit(:name)
  end
end
