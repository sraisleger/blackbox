// Run Transcript Controller — Stimulus controller for run event transcript page
// Polls for new events and appends them to the list. Handles stop button.
// Served at /assets/js/controllers/run_transcript_controller.js

(function () {
  class RunTranscriptController extends Stimulus.Controller {
    static targets = ["list"];
    static values = { runId: String, plugin: String };

    connect() {
      this.pollTimer = null;
      this.lastEventCount = 0;
      this.startPolling();
    }

    disconnect() {
      this.stopPolling();
    }

    startPolling() {
      this.pollTimer = setInterval(() => this.pollEvents(), 2000);
    }

    stopPolling() {
      if (this.pollTimer) {
        clearInterval(this.pollTimer);
        this.pollTimer = null;
      }
    }

    pollEvents() {
      const runId = this.runIdValue;
      const mp = this._mountPath();
      fetch(`${mp}/api/runs/${runId}/events?limit=200`)
        .then(r => r.json())
        .then(data => {
          if (data.events) {
            this.renderEvents(data.events, data.status);
          }
        })
        .catch(err => console.error("[RunTranscript] Poll failed:", err));
    }

    renderEvents(events, status) {
      if (!this.hasListTarget) return;

      const container = this.listTarget;

      if (events.length === 0) {
        container.innerHTML = "";
        const p = document.createElement("p");
        p.className = "text-base-content/40 py-4 text-center";
        p.textContent = "No events captured yet.";
        container.appendChild(p);
        return;
      }

      if (events.length === this.lastEventCount) return;
      this.lastEventCount = events.length;

      container.innerHTML = "";

      events.forEach(ev => {
        const row = document.createElement("div");
        row.className = "flex items-start gap-2 py-1.5 border-b border-base-content/5";

        const time = document.createElement("span");
        time.className = "text-xs text-base-content/30 font-mono w-20 shrink-0";
        const ts = ev.timestamp ? new Date(ev.timestamp) : new Date();
        time.textContent = ts.toLocaleTimeString();
        row.appendChild(time);

        const badge = document.createElement("span");
        badge.className = "badge badge-sm badge-outline font-mono shrink-0";
        badge.textContent = ev.name || "unknown";
        row.appendChild(badge);

        const desc = document.createElement("span");
        desc.className = "text-sm text-base-content/60 flex-1 break-all";
        desc.textContent = JSON.stringify(ev.data || {}).slice(0, 200);
        row.appendChild(desc);

        container.appendChild(row);
      });

      container.scrollTop = container.scrollHeight;

      if (status && status !== "running") {
        this.stopPolling();
      }
    }

    stop() {
      const runId = this.runIdValue;
      const csrfToken = this.getCsrfToken();
      const mp = this._mountPath();

      fetch(`${mp}/api/runs/${runId}/stop`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        }
      })
        .then(r => r.json())
        .then(() => {
          this.stopPolling();
          if (this.hasListTarget) {
            const msg = document.createElement("p");
            msg.className = "text-warning py-2 text-center";
            msg.textContent = "Run stopped.";
            this.listTarget.appendChild(msg);
          }
        })
        .catch(err => console.error("[RunTranscript] Stop failed:", err));
    }

    getCsrfToken() {
      const meta = document.querySelector('meta[name="csrf-token"]');
      return meta ? meta.getAttribute("content") : "";
    }

    _mountPath() {
      const meta = document.querySelector('meta[name="blackbox-mount-path"]');
      return meta ? meta.content : "/blackbox";
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.RunTranscript = RunTranscriptController;
})();
