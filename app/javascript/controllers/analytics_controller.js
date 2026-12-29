// Blackbox Analytics Controller
// Stimulus controller for analytics dashboard — loads Chart.js and renders charts

(function () {
  class AnalyticsController extends Stimulus.Controller {
    static targets = ["chart"];
    static values = { data: String };

    connect() {
      this._loadChartJs().then(() => {
        this._renderCharts();
      });
    }

    _loadChartJs() {
      if (window.Chart) return Promise.resolve();

      return new Promise((resolve, reject) => {
        const script = document.createElement("script");
        script.src = "https://cdn.jsdelivr.net/npm/chart.js@4.4.1/dist/chart.umd.min.js";
        script.onload = () => resolve();
        script.onerror = () => reject(new Error("Failed to load Chart.js"));
        document.head.appendChild(script);
      });
    }

    _renderCharts() {
      const stats = JSON.parse(this.dataValue || "{}");
      const colors = [
        "#3b82f6", "#ef4444", "#10b981", "#f59e0b",
        "#8b5cf6", "#ec4899", "#06b6d4", "#84cc16"
      ];

      this.chartTargets.forEach(canvas => {
        const chartType = canvas.dataset.chartType;
        const chartId = canvas.dataset.chartId;
        const ctx = canvas.getContext("2d");

        let config;

        if (chartId === "cost-by-provider") {
          const data = stats.by_provider || {};
          config = {
            type: "doughnut",
            data: {
              labels: Object.keys(data),
              datasets: [{
                data: Object.values(data),
                backgroundColor: colors
              }]
            },
            options: { responsive: true, maintainAspectRatio: false }
          };
        } else if (chartId === "cost-by-model") {
          const data = stats.by_model || {};
          config = {
            type: "bar",
            data: {
              labels: Object.keys(data),
              datasets: [{
                label: "Cost ($)",
                data: Object.values(data),
                backgroundColor: colors[0]
              }]
            },
            options: { responsive: true, maintainAspectRatio: false, indexAxis: "y" }
          };
        } else if (chartId === "latency-over-time") {
          const recent = stats.recent || [];
          config = {
            type: "line",
            data: {
              labels: recent.map(r => r.created_at?.split("T")[1]?.substring(0, 8) || ""),
              datasets: [{
                label: "Latency (ms)",
                data: recent.map(r => r.latency || 0),
                borderColor: colors[2],
                fill: false
              }]
            },
            options: { responsive: true, maintainAspectRatio: false }
          };
        } else if (chartId === "tokens-over-time") {
          const recent = stats.recent || [];
          config = {
            type: "bar",
            data: {
              labels: recent.map(r => r.created_at?.split("T")[1]?.substring(0, 8) || ""),
              datasets: [{
                label: "Tokens",
                data: recent.map(r => r.tokens || 0),
                backgroundColor: colors[1]
              }]
            },
            options: { responsive: true, maintainAspectRatio: false }
          };
        }

        if (config && window.Chart) {
          new Chart(ctx, config);
        }
      });
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.Analytics = AnalyticsController;
})();
