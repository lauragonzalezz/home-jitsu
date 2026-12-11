require "test_helper"

class MessagePolicyTest < ActiveSupport::TestCase
  setup do
    @chatroom = chatrooms(:alice_bob)
  end

  test "a participant can post in the chatroom" do
    assert MessagePolicy.new(users(:alice), Message.new(chatroom: @chatroom)).create?
  end

  test "a non-participant cannot post in the chatroom" do
    assert_not MessagePolicy.new(users(:carol), Message.new(chatroom: @chatroom)).create?
  end
end
