# Members live in user_a_id/user_b_id now (see AddMembersToChatrooms), and
# nothing has read the name since. Rolling back restores the column empty;
# rolling back AddMembersToChatrooms after it fills the names in again.
class RemoveNameFromChatrooms < ActiveRecord::Migration[8.0]
  def change
    remove_column :chatrooms, :name, :string
  end
end
