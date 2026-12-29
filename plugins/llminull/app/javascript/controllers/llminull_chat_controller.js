// plugins/llminull/app/javascript/controllers/llminull_chat_controller.js
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "feed"]

  connect() {
    this.subscribeToEvents()
  }

  submit(event) {
    event.preventDefault()
    const text = this.inputTarget.value.trim()
    if (!text) return

    this.appendMessage(text, "player")
    this.inputTarget.value = ""

    fetch(`/api/plugins/llminull/runs/${this.runIdValue}/events`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
      },
      body: JSON.stringify({ event: "llminull.player_input", data: { text: text } })
    }).catch(() => { })
  }

  appendMessage(text, role) {
    const div = document.createElement("div")
    div.className = role === "player"
      ? "chat chat-end"
      : "chat chat-start"

    const bubble = document.createElement("div")
    bubble.className = role === "player"
      ? "chat-bubble bg-transparent text-gray-500 text-sm border-l-2 border-gray-600 rounded-none"
      : "chat-bubble bg-transparent text-gray-400 text-sm border-l-2 border-gray-700 rounded-none italic"

    this.renderWithPauses(bubble, text)
    div.appendChild(bubble)
    this.feedTarget.appendChild(div)
    this.feedTarget.scrollTop = this.feedTarget.scrollHeight
  }

  renderWithPauses(element, text) {
    const parts = text.split(/\*\*/)
    parts.forEach((part, i) => {
      if (i > 0) {
        const pause = document.createElement("span")
        pause.className = "inline-block w-2"
        pause.textContent = " "
        element.appendChild(pause)
      }
      element.appendChild(document.createTextNode(part))
    })
  }

  subscribeToEvents() {
    if (typeof consumer === "undefined") return

    this.subscription = consumer.subscriptions.create(
      { channel: "Blackbox::EventChannel", pattern: "llminull.**" },
      {
        received: (data) => {
          if (data.event === "llminull.narrator_message") {
            this.appendMessage(data.data.text, "narrator")
          }
        }
      }
    )
  }

  disconnect() {
    this.subscription?.unsubscribe()
  }
}
