// Blackbox Chat Controller
// Stimulus controller for session chat UI — sends messages and appends responses

(function () {
  class ChatController extends Stimulus.Controller {
    static targets = ["input", "messages"];
    static values = { sessionId: String };

    send(event) {
      event.preventDefault();
      this._sendMessage();
    }

    sendOnEnter(event) {
      if (event.key === "Enter" && !event.shiftKey) {
        event.preventDefault();
        this._sendMessage();
      }
    }

    _sendMessage() {
      const text = this.inputTarget.value.trim();
      if (!text) return;

      this._appendBubble(text, "user");
      this.inputTarget.value = "";

      var mp = document.querySelector('meta[name="blackbox-mount-path"]');
      var mountPath = mp ? mp.content : "/blackbox";

      fetch(`${mountPath}/api/sessions/${this.sessionIdValue}`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || ""
        },
        body: JSON.stringify({ message: text })
      }).then(r => r.json()).then(data => {
        if (data && data.content) {
          this._appendBubble(data.content, "assistant");
        }
      }).catch(() => {
        this._appendBubble("(Error: could not send message)", "system");
      });
    }

    _appendBubble(text, role) {
      const wrap = document.createElement("div");
      const endClass = role === "user" ? "chat-end" : "chat-start";
      const bubbleClass = role === "user" ? "chat-bubble chat-bubble-primary" : "chat-bubble";
      const badgeClass = role === "user" ? "badge-primary" : (role === "system" ? "badge-ghost" : "badge-secondary");

      wrap.className = `chat ${endClass}`;
      wrap.innerHTML = `
        <div class="chat-header mb-1">
          <span class="badge badge-sm ${badgeClass}">${role}</span>
          <span class="text-xs text-base-content/30 ml-2">${new Date().toLocaleTimeString()}</span>
        </div>
        <div class="${bubbleClass}">${this._escape(text)}</div>
      `;
      this.messagesTarget.appendChild(wrap);
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight;
    }

    _escape(str) {
      const div = document.createElement("div");
      div.textContent = str;
      return div.innerHTML;
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.Chat = ChatController;
})();
