require "test_helper"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  setup do
    @alice = users(:alice)
    @chatroom = chatrooms(:alice_bob)
    sign_in @alice
  end

  test "create saves the message and answers head :ok for the live insert" do
    assert_difference -> { @chatroom.messages.count }, 1 do
      post chatroom_messages_path(@chatroom), params: { message: { content: "On my way" } }
    end
    assert_response :ok
    assert_empty response.body

    message = @chatroom.messages.order(:created_at).last
    assert_equal "On my way", message.content
    assert_equal @alice, message.user
  end

  test "create broadcasts the rendered message to the chatroom" do
    assert_broadcasts(ChatroomChannel.broadcasting_for(@chatroom), 1) do
      post chatroom_messages_path(@chatroom), params: { message: { content: "Oss" } }
    end
  end

  test "create notifies the recipient with the badge and a rerendered card" do
    bob = users(:bob)
    broadcasts = capture_broadcasts(NotificationsChannel.broadcasting_for(bob)) do
      post chatroom_messages_path(@chatroom), params: { message: { content: "Oss" } }
    end

    assert_equal 1, broadcasts.size
    payload = broadcasts.first
    assert_equal "messages", payload["badge"]
    assert_equal @chatroom.id, payload["chatroom_id"]
    # The card is rendered from bob's perspective: it carries the new message and
    # the unread dot, and links back to this conversation.
    assert_includes payload["card"], "data-chatroom-id=\"#{@chatroom.id}\""
    assert_includes payload["card"], "Oss"
    assert_includes payload["card"], "purple-circle"
  end

  test "create marks the room read for the sender" do
    # The fixture leaves bob's reply unread for alice; sending clears it.
    assert @chatroom.unread_messages_for(@alice).exists?

    post chatroom_messages_path(@chatroom), params: { message: { content: "On my way" } }

    assert_not @chatroom.unread_messages_for(@alice).exists?
  end

  test "create refuses a non-participant and broadcasts nothing" do
    sign_in users(:carol)

    assert_no_difference -> { @chatroom.messages.count } do
      assert_no_broadcasts(ChatroomChannel.broadcasting_for(@chatroom)) do
        post chatroom_messages_path(@chatroom), params: { message: { content: "Not my room" } }
      end
    end
    assert_redirected_to root_path
  end

  test "create rejects a blank message without saving" do
    assert_no_difference -> { @chatroom.messages.count } do
      post chatroom_messages_path(@chatroom), params: { message: { content: "" } }
    end
    assert_response :unprocessable_entity
  end
end
