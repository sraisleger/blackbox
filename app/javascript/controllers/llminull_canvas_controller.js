// LLMINULL Canvas Controller — Droste zoom engine + visual effects
// Served at /assets/js/controllers/llminull_canvas_controller.js

(function () {
  class LlminullCanvasController extends Stimulus.Controller {
    static targets = ["viewport"];
    static values = { zoomSpeed: Number, frames: Array };

    connect() {
      this.ctx = this.viewportTarget.getContext("2d");
      this.isMoving = false;
      this.scale = 1.0;
      this.depthFactor = 4.0;
      this.isFlickering = false;
      this.flickerDuration = 0;
      this.isBreathing = false;
      this.breathPhase = 0.0;
      this.breathDuration = 0;
      this.hallwayIndex = 0;

      this.hallways = this.resolveFrames();

      this.currentImage = new Image();
      this.nextImage = new Image();

      var self = this;
      var onImageLoad = function () { self.drawFrame(); };
      this.currentImage.onload = onImageLoad;
      this.nextImage.onload = onImageLoad;

      if (this.hallways.length > 0) {
        this.currentImage.src = this.hallways[0];
        this.nextImage.src = this.hallways[this.hallways.length > 1 ? 1 : 0];
      }

      this._resizeBound = this.resizeCanvas.bind(this);
      window.addEventListener("resize", this._resizeBound);
      this.resizeCanvas();
    }

    resolveFrames() {
      if (this.hasFramesValue && this.framesValue.length > 0) return this.framesValue;
      var mp = document.querySelector('meta[name="blackbox-mount-path"]');
      var mountPath = mp ? mp.content : "/blackbox";
      return [
        mountPath + "/assets/images/llminull/hallway_a.svg",
        mountPath + "/assets/images/llminull/hallway_b.svg",
        mountPath + "/assets/images/llminull/hallway_c.svg"
      ];
    }

    resizeCanvas() {
      var rect = this.viewportTarget.getBoundingClientRect();
      var dpr = window.devicePixelRatio || 1;
      var w = Math.max(1, Math.floor(rect.width));
      var h = Math.max(1, Math.floor(rect.height));
      this.viewportTarget.width = Math.floor(w * dpr);
      this.viewportTarget.height = Math.floor(h * dpr);
      this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      this.cssWidth = w;
      this.cssHeight = h;
      this.centerX = w / 2;
      this.centerY = h / 2;
      this.drawFrame();
    }

    startMoving() {
      this.isMoving = true;
      this._loopBound = this.gameLoop.bind(this);
      this.animationFrame = requestAnimationFrame(this._loopBound);
    }

    stopMoving() {
      this.isMoving = false;
      if (this.animationFrame) cancelAnimationFrame(this.animationFrame);
    }

    gameLoop() {
      if (!this.isMoving) return;
      this.scale *= this.zoomSpeedValue || 1.002;
      if (this.scale >= this.depthFactor) {
        this.triggerTransition();
      }
      this.drawFrame();
      this.animationFrame = requestAnimationFrame(this._loopBound);
    }

    triggerTransition() {
      if (this.hallways.length === 0) return;
      // the frame we were zooming into becomes the frame we stand in
      var swap = this.currentImage;
      this.currentImage = this.nextImage;
      this.nextImage = swap;
      this.scale = 1.0;

      this.hallwayIndex = (this.hallwayIndex + 1) % this.hallways.length;
      var nextIdx = (this.hallwayIndex + 1) % this.hallways.length;
      this.nextImage.src = this.hallways[nextIdx];
    }

    triggerDistortion(effectType) {
      if (effectType === "FLICKER") {
        this.isFlickering = true;
        this.flickerDuration = 30;
      } else if (effectType === "BREATHE") {
        this.isBreathing = true;
        this.breathPhase = 0.0;
        this.breathDuration = 180;
      }
    }

    drawFrame() {
      if (this.isFlickering && this.flickerDuration > 0) {
        this.flickerDuration--;
        this.ctx.globalAlpha = Math.random() > 0.5 ? 0.1 : 1.0;
        if (this.flickerDuration === 0) {
          this.isFlickering = false;
          this.ctx.globalAlpha = 1.0;
        }
      }

      this.ctx.fillStyle = "black";
      this.ctx.fillRect(0, 0, this.cssWidth, this.cssHeight);

      var breathModifier = 1.0;
      if (this.isBreathing && this.breathDuration > 0) {
        this.breathDuration--;
        this.breathPhase += 0.1;
        breathModifier = 1.0 + (Math.sin(this.breathPhase) * 0.05);
        if (this.breathDuration === 0) {
          this.isBreathing = false;
        }
      }

      var self = this;
      var drawCentered = function (img, baseScale) {
        if (!img.complete || !img.naturalWidth) return;
        // cover-fit the frame to the viewport, then apply the droste zoom on top
        var cover = Math.max(self.cssWidth / img.naturalWidth, self.cssHeight / img.naturalHeight);
        var distortedScale = cover * baseScale * breathModifier;
        var w = img.naturalWidth * distortedScale;
        var h = img.naturalHeight * distortedScale;
        var x = self.centerX - (w / 2);
        var y = self.centerY - (h / 2);
        self.ctx.drawImage(img, x, y, w, h);
      };

      // deepest frame first so the nearer hallway paints over it
      drawCentered(this.nextImage, this.scale / this.depthFactor);
      drawCentered(this.currentImage, this.scale);

      this.ctx.globalAlpha = 1.0;
    }

    disconnect() {
      window.removeEventListener("resize", this._resizeBound);
      if (this.animationFrame) cancelAnimationFrame(this.animationFrame);
    }
  }

  window.BlackboxControllers = window.BlackboxControllers || {};
  window.BlackboxControllers.LlminullCanvas = LlminullCanvasController;
})();
