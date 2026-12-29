// LLMINULL Room Controller — hook interactions + modal management
// Served at /assets/js/controllers/llminull_room_controller.js

(function () {
  class LlminullRoomController extends Stimulus.Controller {
    static targets = ["hook", "modal", "modalImage", "modalTitle", "modalDescription"];

    connect() {
      var self = this;
      this._hookClickHandler = function (event) {
        self.inspectHook(event);
      };
      this.hookTargets.forEach(function (hook) {
        hook.addEventListener("click", self._hookClickHandler);
      });
    }

    inspectHook(event) {
      var hookEl = event.currentTarget;
      var hookId = hookEl.dataset.hookId;
      var roomId = hookEl.dataset.roomId;
      var interaction = hookEl.dataset.interaction || "text";

      if (interaction === "modal") {
        this.openModal(hookId, roomId);
      }

      hookEl.classList.add("btn-disabled");
      hookEl.classList.add("opacity-30");
    }

    openModal(hookId, roomId) {
      var hookData = this.getHookData(hookId, roomId);
      if (!hookData) return;

      this.modalImageTarget.src = hookData.image || "";
      this.modalTitleTarget.textContent = hookData.title || "";
      this.modalDescriptionTarget.textContent = hookData.description || "";
      this.modalTarget.classList.remove("hidden");
    }

    closeModal() {
      this.modalTarget.classList.add("hidden");
    }

    getHookData(hookId, roomId) {
      if (window.LLMINULL_HOOKS && window.LLMINULL_HOOKS[roomId]) {
        return window.LLMINULL_HOOKS[roomId][hookId];
      }
      return null;
    }

    disconnect() {
      var self = this;
      this.hookTargets.forEach(function (hook) {
        hook.removeEventListener("click", self._hookClickHandler);
      });
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.LlminullRoom = LlminullRoomController;
})();
