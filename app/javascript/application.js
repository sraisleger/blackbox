// Blackbox JS loader — served at /assets/js/application.js
// Loads Stimulus from CDN and registers controllers.
// No build step required.

(function () {
  const MOUNT_PATH = document.querySelector('meta[name="blackbox-mount-path"]')?.content || "/blackbox";
  const STIMULUS_VERSION = "3.2.1";
  const STIMULUS_CDN = `https://cdn.jsdelivr.net/npm/@hotwired/stimulus@${STIMULUS_VERSION}/dist/stimulus.umd.js`;

  function loadScript(src, onload, onerror) {
    const script = document.createElement("script");
    script.src = src;
    script.onload = onload;
    script.onerror = onerror;
    document.head.appendChild(script);
  }

  function loadStimulus() {
    if (window.Stimulus) {
      initControllers();
      return;
    }

    loadScript(STIMULUS_CDN, function () {
      const { Application } = window.Stimulus;
      window.blackboxApp = Application.start();
      window.blackboxApp.debug = false;
      initControllers();
    }, function () {
      console.error("[Blackbox] Failed to load Stimulus from CDN");
    });
  }

  function initControllers() {
    const app = window.blackboxApp;
    if (!app) return;

    // Event Feed Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/event_feed_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.EventFeed) {
        app.register("event-feed", window.BlackboxControllers.EventFeed);
      }
    });

    // HITL Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/hitl_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.HITL) {
        app.register("hitl", window.BlackboxControllers.HITL);
      }
    });

    // HITL Queue Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/hitl_queue_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.HITLQueue) {
        app.register("hitl-queue", window.BlackboxControllers.HITLQueue);
      }
    });

    // Chat Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/chat_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.Chat) {
        app.register("chat", window.BlackboxControllers.Chat);
      }
    });

    // Analytics Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/analytics_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.Analytics) {
        app.register("analytics", window.BlackboxControllers.Analytics);
      }
    });

    // Plugin Run Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/plugin_run_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.PluginRun) {
        app.register("plugin-run", window.BlackboxControllers.PluginRun);
      }
    });

    // Run Transcript Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/run_transcript_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.RunTranscript) {
        app.register("run-transcript", window.BlackboxControllers.RunTranscript);
      }
    });

    // LLMINULL Canvas Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/llminull_canvas_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.LlminullCanvas) {
        app.register("llminull-canvas", window.BlackboxControllers.LlminullCanvas);
      }
    });

    // LLMINULL Chat Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/llminull_chat_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.LlminullChat) {
        app.register("llminull-chat", window.BlackboxControllers.LlminullChat);
      }
    });

    // LLMINULL Room Controller
    loadScript(`${MOUNT_PATH}/assets/js/controllers/llminull_room_controller.js`, function () {
      if (window.BlackboxControllers && window.BlackboxControllers.LlminullRoom) {
        app.register("llminull-room", window.BlackboxControllers.LlminullRoom);
      }
    });
  }

  // ActionCable consumer — uses the same WebSocket connection
  function loadActionCable() {
    if (window.ActionCable) {
      window.blackboxConsumer = window.ActionCable.createConsumer();
      document.dispatchEvent(new CustomEvent("blackbox:consumer-ready"));
      loadStimulus();
      return;
    }

    loadScript("https://cdn.jsdelivr.net/npm/@rails/actioncable@7.1.0/app/assets/javascripts/actioncable.js", function () {
      window.blackboxConsumer = window.ActionCable.createConsumer();
      document.dispatchEvent(new CustomEvent("blackbox:consumer-ready"));
      loadStimulus();
    }, function () {
      console.error("[Blackbox] Failed to load ActionCable from CDN");
      loadStimulus();
    });
  }

  // Auto-init on DOMContentLoaded
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", loadActionCable);
  } else {
    loadActionCable();
  }
})();
