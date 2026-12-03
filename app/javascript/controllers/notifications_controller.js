import { Controller } from "@hotwired/stimulus"
import { createConsumer } from "@rails/actioncable"

// Connects to data-controller="notifications"
// Subscribes to the per-user NotificationsChannel and lights up the matching
// footer badge live, so the unread dot appears without a page reload.
export default class extends Controller {
  static targets = ["messages", "notifications"]

  connect() {
    // Only signed-in footers carry the badge targets; without them there's
    // nothing to update (and the cable connection would be rejected anyway).
    if (!this.hasMessagesTarget && !this.hasNotificationsTarget) return

    this.channel = createConsumer().subscriptions.create(
      { channel: "NotificationsChannel" },
      { received: data => this.#markUnread(data) }
    )
  }

  disconnect() {
    this.channel?.unsubscribe()
  }

  #markUnread(data) {
    // Let the my_messages list (if it's on screen) refresh the matching
    // conversation card from the broadcast, whether or not the badge lights.
    if (data.badge === "messages" && data.card) {
      document.dispatchEvent(new CustomEvent("conversations:message", { detail: data }))
    }

    // A new message in the room we're already viewing isn't "unread" to us, so
    // don't light the Messages badge for it.
    if (data.badge === "messages" && this.#viewingChatroom(data.chatroom_id)) return

    const link = data.badge === "messages"
      ? (this.hasMessagesTarget ? this.messagesTarget : null)
      : (this.hasNotificationsTarget ? this.notificationsTarget : null)

    if (!link || link.classList.contains("new")) return

    link.classList.add("new")
    const label = document.createElement("span")
    label.className = "visually-hidden"
    label.textContent = " (unread)"
    link.appendChild(label)
  }

  // Is the chatroom that triggered this badge the one open on the page right
  // now? The open chat carries its id on the chatroom-subscription controller.
  #viewingChatroom(chatroomId) {
    if (chatroomId == null) return false

    const open = document.querySelector("[data-chatroom-subscription-chatroom-id-value]")
    return open !== null &&
      Number(open.dataset.chatroomSubscriptionChatroomIdValue) === chatroomId
  }
}
