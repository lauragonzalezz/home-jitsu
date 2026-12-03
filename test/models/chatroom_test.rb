require "test_helper"

class ChatroomTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    # Chatroom names encode the two participants' ids, e.g. "chatroom_1_2_".
    @chatroom = Chatroom.create!(name: "chatroom_#{@alice.id}_#{@bob.id}_")
  end

  test "other_user returns the participant who is not the current user" do
    assert_equal @bob, @chatroom.other_user(@alice)
    assert_equal @alice, @chatroom.other_user(@bob)
  end

  test "a chatroom has many messages" do
    @chatroom.messages.create!(user: @alice, content: "hey")
    @chatroom.messages.create!(user: @bob, content: "oss")
    assert_equal 2, @chatroom.messages.count
  end

  test "unread_messages_for returns the other user's messages when nothing is read" do
    first  = @chatroom.messages.create!(user: @bob, content: "hi")
    @chatroom.messages.create!(user: @alice, content: "hey")
    second = @chatroom.messages.create!(user: @bob, content: "roll?")

    assert_equal [ first, second ], @chatroom.unread_messages_for(@alice).order(:id).to_a
  end

  test "a user's own messages never count as unread" do
    @chatroom.messages.create!(user: @alice, content: "hey")
    assert_empty @chatroom.unread_messages_for(@alice)
  end

  test "first_unread_message_for is the oldest unread message from the other user" do
    oldest = @chatroom.messages.create!(user: @bob, content: "first")
    @chatroom.messages.create!(user: @bob, content: "second")

    assert_equal oldest, @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for clears unread up to the latest message" do
    @chatroom.messages.create!(user: @bob, content: "hi")
    @chatroom.messages.create!(user: @bob, content: "there")

    @chatroom.mark_read_for(@alice)

    assert_empty @chatroom.unread_messages_for(@alice)
    assert_nil @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for keeps a single read marker per user" do
    @chatroom.messages.create!(user: @bob, content: "one")
    @chatroom.mark_read_for(@alice)
    @chatroom.messages.create!(user: @bob, content: "two")
    @chatroom.mark_read_for(@alice)

    assert_equal 1, @chatroom.chatroom_reads.where(user: @alice).count
  end

  test "messages sent after the read marker are unread again" do
    @chatroom.messages.create!(user: @bob, content: "old")
    @chatroom.mark_read_for(@alice)
    fresh = @chatroom.messages.create!(user: @bob, content: "new")

    assert_equal [ fresh ], @chatroom.unread_messages_for(@alice).to_a
    assert_equal fresh, @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for is a no-op for an empty room" do
    assert_nothing_raised { @chatroom.mark_read_for(@alice) }
    assert_empty @chatroom.chatroom_reads
  end
end
