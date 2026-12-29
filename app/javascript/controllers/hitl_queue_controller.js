// HITL Queue Controller — listens for HITL events via ActionCable
// and dynamically inserts approval cards into the queue container.
// Served at /assets/js/controllers/hitl_queue_controller.js

(function () {
  class HITLQueueController extends Stimulus.Controller {
    static targets = ["container"];

    connect() {
      this.subscription = null;
      if (window.blackboxConsumer) {
        this.subscribe();
      } else {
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
        { channel: "Blackbox::EventChannel", pattern: "hitl.**" },
        {
          received: (data) => this.handleEvent(data)
        }
      );
    }

    handleEvent(data) {
      const eventName = data.event || data.name;
      if (!eventName) return;

      if (eventName === "hitl.decision_requested") {
        this.addApprovalCard(data.data || {});
      } else if (eventName === "hitl.decision_resolved") {
        this.removeCard(data.data || {});
      }
    }

    addApprovalCard(payload) {
      if (!this.hasContainerTarget) return;
      const id = payload.interaction_id;
      if (!id) return;

      // Don't duplicate
      if (this.containerTarget.querySelector(`[data-hitl-interaction-id-value="${id}"]`)) return;

      const card = document.createElement("div");
      card.className = "alert alert-warning shadow-lg";
      card.setAttribute("data-controller", "hitl");
      card.setAttribute("data-hitl-interaction-id-value", id);

      const content = document.createElement("div");
      content.className = "space-y-3 flex-1";

      const title = document.createElement("h3");
      title.className = "font-bold";
      title.textContent = "Human Input Required";
      content.appendChild(title);

      if (payload.prompt) {
        const prompt = document.createElement("p");
        prompt.className = "text-sm";
        prompt.textContent = payload.prompt;
        content.appendChild(prompt);
      }

      const btnRow = document.createElement("div");
      btnRow.className = "flex gap-2";

      const options = payload.options || ["approve", "reject"];
      options.forEach((option) => {
        const btn = document.createElement("button");
        btn.className = "btn btn-sm " + this.buttonClass(option);
        btn.textContent = this.humanize(option);
        btn.setAttribute("data-action", "click->hitl#decide");
        btn.setAttribute("data-hitl-decision-value", option);
        btnRow.appendChild(btn);
      });

      content.appendChild(btnRow);
      card.appendChild(content);
      this.containerTarget.appendChild(card);
    }

    removeCard(payload) {
      if (!this.hasContainerTarget) return;
      const id = payload.interaction_id;
      if (!id) return;

      const card = this.containerTarget.querySelector(`[data-hitl-interaction-id-value="${id}"]`);
      if (card) card.remove();
    }

    buttonClass(option) {
      const s = String(option).toLowerCase();
      if (s.match(/approve|accept|yes/)) return "btn-success";
      if (s.match(/reject|deny|no/)) return "btn-error";
      if (s.match(/override/)) return "btn-warning";
      return "btn-primary";
    }

    humanize(option) {
      return String(option).replace(/_/g, " ").replace(/\b\w/g, (c) => c.toUpperCase());
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.HITLQueue = HITLQueueController;
})();
