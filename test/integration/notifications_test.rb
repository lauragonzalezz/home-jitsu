require "test_helper"

class NotificationsTest < ActionDispatch::IntegrationTest
  test "the notifications page renders a received notification" do
    # carol RSVPs to alice's event, which notifies alice (the host).
    sign_in users(:carol)
    post guests_path, params: { event_id: events(:open_mat).id }

    sign_in users(:alice)
    get notifications_path
    assert_response :success
    assert_select "strong", /would like to join/
  end

  test "my_messages renders when the user has no chatrooms" do
    sign_in users(:alice)
    get my_messages_path
    assert_response :success
  end

  test "my_messages marks a conversation with unread messages" do
    alice = users(:alice)
    bob = users(:bob)
    chatroom = Chatroom.create!(name: "private_#{[ alice.id, bob.id ].min}_#{[ alice.id, bob.id ].max}_")
    # bob's message is unread for alice (she has no read marker yet), so the
    # conversation row carries the unread dot. Exercises _chat.html.erb.
    chatroom.messages.create!(user: bob, content: "oss")

    sign_in alice
    get my_messages_path
    assert_response :success
    assert_select "a.card-box[href=?]", chatroom_path(chatroom) do
      assert_select ".purple-circle"
      assert_select ".visually-hidden", text: "Unread messages"
    end
  end
end
