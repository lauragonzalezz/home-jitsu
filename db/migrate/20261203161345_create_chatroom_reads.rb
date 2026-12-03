class CreateChatroomReads < ActiveRecord::Migration[8.0]
  def change
    create_table :chatroom_reads do |t|
      t.references :chatroom, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      # The last message the user had seen in this room. Unread = messages from
      # the other participant with a higher id. Nullable: no row (or a null id)
      # means the user has not read anything yet, so everything is unread.
      t.references :last_read_message, null: true, foreign_key: { to_table: :messages }

      t.timestamps
    end

    # One read marker per participant per room.
    add_index :chatroom_reads, [ :chatroom_id, :user_id ], unique: true
  end
end
