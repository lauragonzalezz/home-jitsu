require "test_helper"

class ChatroomsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob   = users(:bob)
    @carol = users(:carol)
    @chatroom = chatrooms(:alice_bob)
    sign_in @alice
  end

  test "show renders the conversation for a member" do
    get chatroom_path(@chatroom)
    assert_response :success

    assert_select ".chatroom .messages", 1
    assert_match "Hey Bob, want to roll this weekend?", response.body
    assert_match "For sure, Saturday open mat?", response.body
  end

  test "show wires up the live-chat Stimulus controller" do
    get chatroom_path(@chatroom)
    assert_response :success

    assert_select "[data-controller=?]", "chatroom-subscription"
    assert_select "[data-chatroom-subscription-chatroom-id-value=?]", @chatroom.id.to_s
    assert_select "[data-chatroom-subscription-current-user-id-value=?]", @alice.id.to_s
    assert_select "[data-chatroom-subscription-target=messages]", 1
    assert_select "[data-chatroom-subscription-target=input]", 1
    assert_select "[data-chatroom-subscription-target=button]", 1
  end

  test "show wires the form to the submit-start and submit-end callbacks" do
    get chatroom_path(@chatroom)

    action = css_select("form.d-flex").first["data-action"]
    assert_includes action, "turbo:submit-start->chatroom-subscription#submitStart"
    assert_includes action, "turbo:submit-end->chatroom-subscription#submitEnd"

    input_action = css_select("[data-chatroom-subscription-target=input]").first["data-action"]
    assert_includes input_action, "input->chatroom-subscription#inputChanged"
  end

  test "show renders a hidden send-failure message for screen readers" do
    get chatroom_path(@chatroom)

    error = css_select("[data-chatroom-subscription-target=error]").first
    assert_not_nil error
    assert_equal "alert", error["role"]
    assert_not_nil error["hidden"]
  end

  test "show renders a New messages divider above the first unread message" do
    # alice has an unread message from bob (reply_from_bob), so the divider shows.
    get chatroom_path(@chatroom)
    assert_response :success

    assert_select ".new-messages-divider[role=separator][aria-label=?]", "New messages"
    assert_select "[data-chatroom-subscription-target=divider]", 1
  end

  test "opening the room marks it read, so reopening shows no divider" do
    get chatroom_path(@chatroom)
    assert_select ".new-messages-divider", 1

    get chatroom_path(@chatroom)
    assert_select ".new-messages-divider", 0
  end

  test "show is forbidden for a user who is not in the room" do
    sign_in @carol
    get chatroom_path(@chatroom)
    assert_redirected_to root_path
    assert_equal "You're not allowed to do that.", flash[:alert]
  end

  test "read marks the room read without rendering it" do
    assert @chatroom.unread_messages_for(@alice).exists?

    patch read_chatroom_path(@chatroom)
    assert_response :ok

    assert_not @chatroom.unread_messages_for(@alice).exists?
  end

  test "read is forbidden for a user who is not in the room" do
    sign_in @carol
    patch read_chatroom_path(@chatroom)
    assert_redirected_to root_path
  end

  test "show renders an empty state when the conversation has no messages" do
    empty_room = create_chatroom(@alice, @carol)

    get chatroom_path(empty_room)
    assert_response :success

    assert_select ".messages .empty-state", 1
    assert_select ".empty-state-title", text: "No messages yet"
  end

  test "my_messages lists conversations that have messages" do
    get my_messages_path
    assert_response :success

    assert_select "a.card-box[href=?]", chatroom_path(@chatroom)
    # The card is tagged with its chatroom id so a live broadcast can find it.
    assert_select "a.card-box[data-chatroom-id=?]", @chatroom.id.to_s
    assert_select ".empty-state", 0
  end

  test "my_messages does not show a stranger's conversation" do
    strangers_room = create_chatroom(@bob, create_lookalike_of(@alice))
    strangers_room.messages.create!(user: @bob, content: "Private to the lookalike")

    get my_messages_path
    assert_response :success

    assert_select "a.card-box[href=?]", chatroom_path(strangers_room), 0
    assert_no_match "Private to the lookalike", response.body
  end

  test "create opens a new room with the other user" do
    assert_difference -> { Chatroom.count }, 1 do
      post chatrooms_path, params: { user_id: @carol.id }
    end

    room = Chatroom.order(:id).last
    assert_redirected_to chatroom_path(room)
    assert room.member?(@alice)
    assert room.member?(@carol)
  end

  test "create reuses the existing room instead of opening a second one" do
    assert_no_difference -> { Chatroom.count } do
      post chatrooms_path, params: { user_id: @bob.id }
    end
    assert_redirected_to chatroom_path(@chatroom)
  end

  test "create refuses a room with yourself" do
    assert_no_difference -> { Chatroom.count } do
      post chatrooms_path, params: { user_id: @alice.id }
    end
    assert_redirected_to root_path
  end

  test "my_messages shows an empty state when there are no conversations" do
    sign_in @carol
    get my_messages_path
    assert_response :success

    assert_select ".empty-state", 1
    assert_select ".empty-state-title", text: "No conversations yet"
  end
end
