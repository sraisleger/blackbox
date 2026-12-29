// LLMINULL Chat Controller — internal monologue feed + ActionCable
// Served at /assets/js/controllers/llminull_chat_controller.js

(function () {
  class LlminullChatController extends Stimulus.Controller {
    static targets = ["input", "feed"];

    connect() {
      if (window.blackboxConsumer) {
        this.subscribeToEvents();
      } else {
        this._consumerReadyHandler = this.subscribeToEvents.bind(this);
        document.addEventListener("blackbox:consumer-ready", this._consumerReadyHandler);
      }
    }

    submit(event) {
      event.preventDefault();
      var text = this.inputTarget.value.trim();
      if (!text) return;

      this.appendMessage(text, "player");
      this.inputTarget.value = "";

      var csrfMeta = document.querySelector('meta[name="csrf-token"]');
      var csrfToken = csrfMeta ? csrfMeta.getAttribute("content") : "";

      var mp = document.querySelector('meta[name="blackbox-mount-path"]');
      var mountPath = mp ? mp.content : "/blackbox";

      fetch(mountPath + "/api/plugins/llminull/input", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({ text: text })
      }).catch(function () { });
    }

    appendMessage(text, role) {
      var div = document.createElement("div");
      div.className = role === "player" ? "chat chat-end" : "chat chat-start";

      var bubble = document.createElement("div");
      bubble.className = role === "player"
        ? "chat-bubble bg-transparent text-gray-500 text-sm border-l-2 border-gray-600 rounded-none"
        : "chat-bubble bg-transparent text-gray-400 text-sm border-l-2 border-gray-700 rounded-none italic";

      this.renderWithPauses(bubble, text);
      div.appendChild(bubble);
      this.feedTarget.appendChild(div);
      this.feedTarget.scrollTop = this.feedTarget.scrollHeight;
    }

    renderWithPauses(element, text) {
      var parts = text.split(/\*\*/);
      for (var i = 0; i < parts.length; i++) {
        if (i > 0) {
          var pause = document.createElement("span");
          pause.className = "inline-block w-2";
          pause.textContent = " ";
          element.appendChild(pause);
        }
        element.appendChild(document.createTextNode(parts[i]));
      }
    }

    subscribeToEvents() {
      var consumer = window.blackboxConsumer;
      if (!consumer) return;

      var self = this;
      this.subscription = consumer.subscriptions.create(
        { channel: "Blackbox::EventChannel", pattern: "llminull.**" },
        {
          received: function (data) {
            if (data.event === "llminull.narrator_message") {
              self.appendMessage(data.data.text, "narrator");
            } else if (data.event === "llminull.effect_triggered") {
              var canvasEl = document.querySelector('[data-controller="llminull-canvas"]');
              if (canvasEl && window.blackboxApp) {
                var controller = window.blackboxApp.getControllerForElementAndIdentifier(canvasEl, "llminull-canvas");
                if (controller) controller.triggerDistortion(data.data.type);
              }
            }
          }
        }
      );
    }

    disconnect() {
      if (this._consumerReadyHandler) {
        document.removeEventListener("blackbox:consumer-ready", this._consumerReadyHandler);
      }
      if (this.subscription) this.subscription.unsubscribe();
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.LlminullChat = LlminullChatController;
})();
