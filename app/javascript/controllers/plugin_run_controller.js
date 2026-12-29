// Plugin Run Controller — Stimulus controller for starting/stopping plugin runs
// Served at /assets/js/controllers/plugin_run_controller.js

(function () {
  class PluginRunController extends Stimulus.Controller {
    static targets = ["spinner", "status", "runs"];
    static values = { plugin: String, runId: String };

    connect() {
      this.pollTimer = null;
      this.startPolling();
    }

    disconnect() {
      this.stopPolling();
    }

    start() {
      this.showSpinner();
      this.setStatus("Starting...");

      const csrfToken = this.getCsrfToken();
      const pluginId = this.pluginValue;

      const mp = this._mountPath();

      fetch(`${mp}/api/plugins/${pluginId}/run`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: JSON.stringify({})
      })
        .then(r => r.json())
        .then(data => {
          if (data.run) {
            this.setStatus("Run started");
            this.refreshRuns();
          } else if (data.error) {
            this.setStatus("Error: " + data.error);
          }
        })
        .catch(err => this.setStatus("Request failed: " + err.message))
        .finally(() => this.hideSpinner());
    }

    stop(event) {
      const runId = event.currentTarget.dataset.pluginRunRunIdValue;
      if (!runId) return;

      const csrfToken = this.getCsrfToken();

      fetch(`${this._mountPath()}/api/runs/${runId}/stop`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        }
      })
        .then(r => r.json())
        .then(data => {
          this.refreshRuns();
        })
        .catch(err => console.error("[PluginRun] Stop failed:", err));
    }

    startPolling() {
      this.pollTimer = setInterval(() => this.refreshRuns(), 3000);
    }

    stopPolling() {
      if (this.pollTimer) {
        clearInterval(this.pollTimer);
        this.pollTimer = null;
      }
    }

    refreshRuns() {
      const pluginId = this.pluginValue;
      fetch(`${this._mountPath()}/api/plugins/${pluginId}/runs`)
        .then(r => r.json())
        .then(data => {
          if (data.runs && this.hasRunsTarget) {
            this.renderRuns(data.runs);
          }
        })
        .catch(err => console.error("[PluginRun] Refresh failed:", err));
    }

    renderRuns(runs) {
      const container = this.runsTarget;
      container.innerHTML = "";

      if (runs.length === 0) {
        const p = document.createElement("p");
        p.className = "text-base-content/40 text-sm";
        p.textContent = "No runs yet. Click Start to begin.";
        container.appendChild(p);
        return;
      }

      runs.slice(0, 10).forEach(run => {
        const row = document.createElement("div");
        row.className = "flex items-center justify-between py-2 border-b border-base-content/5";

        const left = document.createElement("div");
        left.className = "flex items-center gap-3";

        const badge = document.createElement("span");
        const statusClasses = {
          running: "badge badge-sm badge-primary",
          completed: "badge badge-sm badge-success",
          failed: "badge badge-sm badge-error",
          stopped: "badge badge-sm badge-warning"
        };
        badge.className = statusClasses[run.status] || "badge badge-sm badge-ghost";
        badge.textContent = run.status.replace(/_/g, " ").replace(/\b\w/g, c => c.toUpperCase());
        left.appendChild(badge);

        const link = document.createElement("a");
        link.href = `${this._mountPath()}/plugins/${this.pluginValue}/runs/${run.id}`;
        link.className = "link link-hover font-mono text-sm";
        link.textContent = run.id;
        left.appendChild(link);

        row.appendChild(left);

        const right = document.createElement("div");
        right.className = "flex items-center gap-2 text-sm text-base-content/50";

        if (run.started_at) {
          const time = document.createElement("span");
          const d = new Date(run.started_at);
          time.textContent = d.toLocaleTimeString();
          right.appendChild(time);
        }

        if (run.event_count > 0) {
          const events = document.createElement("span");
          events.className = "badge badge-sm badge-ghost";
          events.textContent = run.event_count + " events";
          right.appendChild(events);
        }

        if (run.status === "running") {
          const stopBtn = document.createElement("button");
          stopBtn.className = "btn btn-ghost btn-xs text-error";
          stopBtn.textContent = "Stop";
          stopBtn.dataset.action = "plugin-run#stop";
          stopBtn.dataset.pluginRunRunIdValue = run.id;
          right.appendChild(stopBtn);
        }

        row.appendChild(right);
        container.appendChild(row);
      });
    }

    showSpinner() {
      if (this.hasSpinnerTarget) this.spinnerTarget.classList.remove("hidden");
    }

    hideSpinner() {
      if (this.hasSpinnerTarget) this.spinnerTarget.classList.add("hidden");
    }

    setStatus(msg) {
      if (this.hasStatusTarget) this.statusTarget.textContent = msg;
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
  window.BlackboxControllers.PluginRun = PluginRunController;
})();
