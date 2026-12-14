# Store a chatroom's two members as foreign keys instead of encoding them in
# its name ("private_<low>_<high>_"), which was matched with SQL LIKE and leaked
# rooms to users whose id appeared inside another member's id.
#
# Members are stored ordered (user_a_id < user_b_id), so one unique index
# guarantees a single room per pair whichever user opened it.
class AddMembersToChatrooms < ActiveRecord::Migration[8.0]
  NAME_FORMAT = /\Aprivate_(\d+)_(\d+)_\z/

  def up
    # user_a_id needs no index of its own: it leads the unique pair index below.
    add_reference :chatrooms, :user_a, foreign_key: { to_table: :users }, index: false
    add_reference :chatrooms, :user_b, foreign_key: { to_table: :users }

    select_rows("SELECT id, name FROM chatrooms").each do |id, name|
      match = NAME_FORMAT.match(name.to_s)
      raise "Chatroom #{id} has an unexpected name: #{name.inspect}" unless match

      low, high = match.captures.map(&:to_i).sort
      execute "UPDATE chatrooms SET user_a_id = #{low}, user_b_id = #{high} WHERE id = #{id.to_i}"
    end

    change_column_null :chatrooms, :user_a_id, false
    change_column_null :chatrooms, :user_b_id, false
    add_index :chatrooms, %i[user_a_id user_b_id], unique: true
    add_check_constraint :chatrooms, "user_a_id < user_b_id", name: "chatrooms_members_ordered"
  end

  # Rebuild the names from the members (rooms opened after `up` have none),
  # so the old code can run again.
  def down
    execute "UPDATE chatrooms SET name = 'private_' || user_a_id || '_' || user_b_id || '_'"

    remove_check_constraint :chatrooms, name: "chatrooms_members_ordered"
    remove_reference :chatrooms, :user_b, foreign_key: { to_table: :users }
    remove_reference :chatrooms, :user_a, foreign_key: { to_table: :users }, index: false
  end
end
