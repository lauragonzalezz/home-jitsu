class DeleteMessageNotifications < ActiveRecord::Migration[8.0]
  # Chat unread is now tracked in chatroom_reads, and MessageNotification is
  # gone. Those notifications used the chatroom as their event record, so they
  # are the only noticed events with record_type "Chatroom". Drop them and the
  # per-recipient notifications they created; they are no longer read by anything.
  def up
    event_ids = execute(
      "SELECT id FROM noticed_events WHERE record_type = 'Chatroom'"
    ).map { |row| row["id"] }
    return if event_ids.empty?

    list = event_ids.join(", ")
    execute("DELETE FROM noticed_notifications WHERE event_id IN (#{list})")
    execute("DELETE FROM noticed_events WHERE id IN (#{list})")
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
