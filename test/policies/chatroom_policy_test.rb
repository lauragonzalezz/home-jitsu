require "test_helper"

class ChatroomPolicyTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @chatroom = chatrooms(:alice_bob)
  end

  test "a participant can view the chatroom" do
    assert ChatroomPolicy.new(@alice, @chatroom).show?
    assert ChatroomPolicy.new(@bob, @chatroom).show?
  end

  test "a non-participant cannot view the chatroom" do
    assert_not ChatroomPolicy.new(@carol, @chatroom).show?
  end

  test "a member can open a room with someone else" do
    assert ChatroomPolicy.new(@alice, Chatroom.new(user_a: @alice, user_b: @carol)).create?
  end

  test "a user cannot open a room for two other people" do
    assert_not ChatroomPolicy.new(@carol, @chatroom).create?
  end

  test "a user cannot open a room with themselves" do
    assert_not ChatroomPolicy.new(@alice, Chatroom.new(user_a: @alice, user_b: @alice)).create?
  end

  test "anyone can see their own messages list" do
    assert ChatroomPolicy.new(@carol, Chatroom).my_messages?
  end

  test "scope only returns chatrooms the user participates in" do
    other = create_chatroom(@bob, @carol)
    scope = ChatroomPolicy::Scope.new(@alice, Chatroom).resolve
    assert_includes scope, @chatroom
    assert_not_includes scope, other
  end

  test "scope excludes a room whose member's id contains the user's id" do
    strangers_room = create_chatroom(@bob, create_lookalike_of(@alice))
    scope = ChatroomPolicy::Scope.new(@alice, Chatroom).resolve
    assert_not_includes scope, strangers_room
  end
end
