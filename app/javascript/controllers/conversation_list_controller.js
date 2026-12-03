import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="conversation-list"
// Keeps the my_messages conversation list live: when a message arrives, the
// notifications controller broadcasts the recipient's re-rendered card, and we
// swap it in and move it to the top, matching what a reload would show.
export default class extends Controller {
  static targets = ["list"]

  connect() {
    // The broadcast is delivered by the footer notifications controller and
    // re-dispatched on the document, so we listen there rather than on our own
    // element. Bind once so we can remove the exact same reference on teardown.
    this.onMessage = this.onMessage.bind(this)
    document.addEventListener("conversations:message", this.onMessage)
  }

  disconnect() {
    document.removeEventListener("conversations:message", this.onMessage)
  }

  onMessage(event) {
    const { chatroom_id: chatroomId, card } = event.detail
    if (!card) return

    const incoming = this.#parseCard(card)
    if (!incoming) return

    // Drop the "no conversations yet" placeholder once a real card lands.
    this.listTarget.querySelector(".empty-state")?.remove()

    // Replace the existing card for this room (if any) and move it to the top,
    // since the most recently active conversation sorts first.
    this.listTarget
      .querySelector(`[data-chatroom-id="${chatroomId}"]`)
      ?.remove()
    this.listTarget.prepend(incoming)
  }

  #parseCard(html) {
    const template = document.createElement("template")
    template.innerHTML = html.trim()
    return template.content.firstElementChild
  }
}
