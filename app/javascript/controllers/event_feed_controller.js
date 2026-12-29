// Event Feed Controller — Stimulus controller for live event display
// Served at /assets/js/controllers/event_feed_controller.js

(function () {
  class EventFeedController extends Stimulus.Controller {
    static targets = ["list"];
    static values = { pattern: String };

    connect() {
      this.subscription = null;
      if (window.blackboxConsumer) {
        this.subscribe();
      } else {
        // Wait for consumer to be available
        document.addEventListener("blackbox:consumer-ready", this.subscribe.bind(this));
      }
    }

    disconnect() {
      if (this.subscription) {
        this.subscription.unsubscribe();
        this.subscription = null;
      }
    }

    subscribe() {
      if (this.subscription) return;
      if (!window.blackboxConsumer) return;

      this.subscription = window.blackboxConsumer.subscriptions.create(
        { channel: "Blackbox::EventChannel", pattern: this.patternValue || "*" },
        {
          received: (data) => this.appendEvent(data)
        }
      );
    }

    appendEvent(data) {
      if (!this.hasListTarget) return;

      const item = document.createElement("div");
      item.className = "flex items-center gap-2 py-1 border-b border-base-content/5";

      const badge = document.createElement("span");
      badge.className = "badge badge-sm badge-outline font-mono";
      badge.textContent = data.event || data.name || "unknown";

      const desc = document.createElement("span");
      desc.className = "text-sm text-base-content/60 flex-1 truncate";
      desc.textContent = JSON.stringify(data.data || {}).slice(0, 100);

      const time = document.createElement("span");
      time.className = "text-xs text-base-content/30";
      const ts = data.timestamp ? new Date(data.timestamp) : new Date();
      time.textContent = ts.toLocaleTimeString();

      item.appendChild(badge);
      item.appendChild(desc);
      item.appendChild(time);

      this.listTarget.prepend(item);

      while (this.listTarget.children.length > 100) {
        this.listTarget.removeChild(this.listTarget.lastChild);
      }
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.EventFeed = EventFeedController;
})();
