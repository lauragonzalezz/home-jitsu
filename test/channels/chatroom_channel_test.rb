require "test_helper"

class ChatroomChannelTest < ActionCable::Channel::TestCase
  setup do
    @chatroom = chatrooms(:alice_bob)
  end

  test "a participant is subscribed to the room's stream" do
    stub_connection current_user: users(:alice)
    subscribe id: @chatroom.id

    assert subscription.confirmed?
    assert_has_stream_for @chatroom
  end

  test "a non-participant is rejected and gets no stream" do
    stub_connection current_user: users(:carol)
    subscribe id: @chatroom.id

    assert subscription.rejected?
    assert_no_streams
  end

  test "an unknown room is rejected" do
    stub_connection current_user: users(:alice)
    subscribe id: 0

    assert subscription.rejected?
  end
end
