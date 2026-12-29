import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["hook", "modal", "modalImage", "modalTitle", "modalDescription"]

  connect() {
    this.hookTargets.forEach((hook) => {
      hook.addEventListener("click", this.inspectHook.bind(this))
    })
  }

  inspectHook(event) {
    const hookEl = event.currentTarget
    const hookId = hookEl.dataset.hookId
    const roomId = hookEl.dataset.roomId
    const interaction = hookEl.dataset.interaction || "text"

    if (interaction === "modal") {
      this.openModal(hookId, roomId)
    }
    // Text-only hooks rely on htmx hx-post to submit the event
    // The backend responds and publishes to ActionCable for the chat sidebar

    hookEl.classList.add("btn-disabled")
  }

  openModal(hookId, roomId) {
    const hookData = this.getHookData(hookId, roomId)
    if (!hookData) return

    this.modalImageTarget.src = hookData.image || ""
    this.modalTitleTarget.textContent = hookData.title || ""
    this.modalDescriptionTarget.textContent = hookData.description || ""
    this.modalTarget.classList.remove("hidden")
  }

  closeModal() {
    this.modalTarget.classList.add("hidden")
  }

  getHookData(hookId, roomId) {
    // In production, this could fetch from the backend or use embedded JSON
    return window.LLMINULL_HOOKS?.[roomId]?.[hookId]
  }

  disconnect() {
    this.hookTargets.forEach((hook) => {
      hook.removeEventListener("click", this.inspectHook.bind(this))
    })
  }
}
