// HITL Controller — handles individual HITL approval card interactions
// Served at /assets/js/controllers/hitl_controller.js

(function () {
  class HITLController extends Stimulus.Controller {
    static values = { interactionId: String };

    decide(event) {
      const decision = event.currentTarget.dataset.hitlDecisionValue;
      if (!decision || !this.interactionIdValue) return;

      var mp = document.querySelector('meta[name="blackbox-mount-path"]');
      var mountPath = mp ? mp.content : "/blackbox";
      var csrfMeta = document.querySelector('meta[name="csrf-token"]');
      var csrfToken = csrfMeta ? csrfMeta.getAttribute("content") : "";

      fetch(`${mountPath}/hitl/${this.interactionIdValue}/${decision}`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrfToken
        },
        body: "{}"
      }).then((response) => {
        if (response.ok) {
          this.element.remove();
        }
      }).catch((err) => {
        console.error("[Blackbox HITL] Failed to submit decision:", err);
      });
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.HITL = HITLController;
})();
