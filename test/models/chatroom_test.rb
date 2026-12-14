require "test_helper"

class ChatroomTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @carol = users(:carol)
    @chatroom = create_chatroom(@alice, @carol)
  end

  test "other_user returns the participant who is not the current user" do
    assert_equal @carol, @chatroom.other_user(@alice)
    assert_equal @alice, @chatroom.other_user(@carol)
  end

  test "members are stored ordered by id whichever way they were given" do
    low, high = [ @alice, @carol ].sort_by(&:id)
    room = Chatroom.new(user_a: high, user_b: low)
    room.valid?

    assert_equal [ low, high ], room.members
  end

  test "a pair has only one room" do
    duplicate = Chatroom.new(user_a: @carol, user_b: @alice)

    assert_not duplicate.valid?
    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save(validate: false) }
  end

  test "a user cannot be in a room with themselves" do
    assert_not Chatroom.new(user_a: @alice, user_b: @alice).valid?
  end

  test "between finds the pair's room in either order" do
    assert_equal @chatroom, Chatroom.between(@alice, @carol)
    assert_equal @chatroom, Chatroom.between(@carol, @alice)
    assert_nil Chatroom.between(@carol, users(:bob))
  end

  test "member? is true only for the two members" do
    assert @chatroom.member?(@alice)
    assert @chatroom.member?(@carol)
    assert_not @chatroom.member?(users(:bob))
    assert_not @chatroom.member?(nil)
  end

  test "for_user returns the user's rooms as either member" do
    assert_equal [ @chatroom, chatrooms(:alice_bob) ].sort_by(&:id), Chatroom.for_user(@alice).order(:id).to_a
    assert_equal [ @chatroom ], Chatroom.for_user(@carol).to_a
  end

  test "a chatroom has many messages" do
    @chatroom.messages.create!(user: @alice, content: "hey")
    @chatroom.messages.create!(user: @carol, content: "oss")
    assert_equal 2, @chatroom.messages.count
  end

  test "unread_messages_for returns the other user's messages when nothing is read" do
    first  = @chatroom.messages.create!(user: @carol, content: "hi")
    @chatroom.messages.create!(user: @alice, content: "hey")
    second = @chatroom.messages.create!(user: @carol, content: "roll?")

    assert_equal [ first, second ], @chatroom.unread_messages_for(@alice).order(:id).to_a
  end

  test "a user's own messages never count as unread" do
    @chatroom.messages.create!(user: @alice, content: "hey")
    assert_empty @chatroom.unread_messages_for(@alice)
  end

  test "first_unread_message_for is the oldest unread message from the other user" do
    oldest = @chatroom.messages.create!(user: @carol, content: "first")
    @chatroom.messages.create!(user: @carol, content: "second")

    assert_equal oldest, @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for clears unread up to the latest message" do
    @chatroom.messages.create!(user: @carol, content: "hi")
    @chatroom.messages.create!(user: @carol, content: "there")

    @chatroom.mark_read_for(@alice)

    assert_empty @chatroom.unread_messages_for(@alice)
    assert_nil @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for keeps a single read marker per user" do
    @chatroom.messages.create!(user: @carol, content: "one")
    @chatroom.mark_read_for(@alice)
    @chatroom.messages.create!(user: @carol, content: "two")
    @chatroom.mark_read_for(@alice)

    assert_equal 1, @chatroom.chatroom_reads.where(user: @alice).count
  end

  test "messages sent after the read marker are unread again" do
    @chatroom.messages.create!(user: @carol, content: "old")
    @chatroom.mark_read_for(@alice)
    fresh = @chatroom.messages.create!(user: @carol, content: "new")

    assert_equal [ fresh ], @chatroom.unread_messages_for(@alice).to_a
    assert_equal fresh, @chatroom.first_unread_message_for(@alice)
  end

  test "mark_read_for is a no-op for an empty room" do
    assert_nothing_raised { @chatroom.mark_read_for(@alice) }
    assert_empty @chatroom.chatroom_reads
  end
end
