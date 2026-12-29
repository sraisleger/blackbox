import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["viewport", "roomOverlay"]
  static values = { zoomSpeed: Number }

  connect() {
    this.ctx = this.viewportTarget.getContext("2d")
    this.isMoving = false
    this.scale = 1.0
    this.depthFactor = 10.0
    this.isFlickering = false
    this.flickerDuration = 0
    this.isBreathing = false
    this.breathPhase = 0.0
    this.breathDuration = 0

    this.resizeCanvas()
    window.addEventListener("resize", this.resizeCanvas.bind(this))

    this.currentImage = new Image()
    this.nextImage = new Image()

    let imagesLoaded = 0
    const onImageLoad = () => {
      imagesLoaded++
      if (imagesLoaded === 2) this.drawFrame()
    }

    this.currentImage.onload = onImageLoad
    this.currentImage.src = "/assets/images/llminull/hallway_a.svg"
    this.nextImage.onload = onImageLoad
    this.nextImage.src = "/assets/images/llminull/hallway_b.svg"
  }

  resizeCanvas() {
    const rect = this.viewportTarget.getBoundingClientRect()
    this.viewportTarget.width = rect.width
    this.viewportTarget.height = rect.height
    this.centerX = rect.width / 2
    this.centerY = rect.height / 2
    if (this.currentImage.complete) this.drawFrame()
  }

  startMoving() {
    this.isMoving = true
    this.roomOverlayTarget.classList.add("hidden")
    this.animationFrame = requestAnimationFrame(this.gameLoop.bind(this))
  }

  stopMoving() {
    this.isMoving = false
    cancelAnimationFrame(this.animationFrame)
  }

  gameLoop() {
    if (!this.isMoving) return
    this.scale *= this.zoomSpeedValue
    if (this.scale >= this.depthFactor) {
      this.triggerTransition()
    }
    this.drawFrame()
    this.animationFrame = requestAnimationFrame(this.gameLoop.bind(this))
  }

  triggerTransition() {
    this.currentImage.src = this.nextImage.src
    this.scale = 1.0
    // In production: fetch next hallway from backend
    this.nextImage.src = "/assets/images/llminull/hallway_c.svg"
  }

  triggerDistortion(effectType) {
    if (effectType === 'FLICKER') {
      this.isFlickering = true
      this.flickerDuration = 30
    } else if (effectType === 'BREATHE') {
      this.isBreathing = true
      this.breathPhase = 0.0
      this.breathDuration = 180
    }
  }

  drawFrame() {
    // Flicker effect
    if (this.isFlickering && this.flickerDuration > 0) {
      this.flickerDuration--
      this.ctx.globalAlpha = Math.random() > 0.5 ? 0.1 : 1.0
      if (this.flickerDuration === 0) {
        this.isFlickering = false
        this.ctx.globalAlpha = 1.0
      }
    }

    this.ctx.fillStyle = "black"
    this.ctx.fillRect(0, 0, this.viewportTarget.width, this.viewportTarget.height)

    // Breathing effect
    let breathModifier = 1.0
    if (this.isBreathing && this.breathDuration > 0) {
      this.breathDuration--
      this.breathPhase += 0.1
      breathModifier = 1.0 + (Math.sin(this.breathPhase) * 0.05)
      if (this.breathDuration === 0) {
        this.isBreathing = false
      }
    }

    const drawCentered = (img, baseScale) => {
      if (!img.complete) return
      const distortedScale = baseScale * breathModifier
      const w = img.width * distortedScale
      const h = img.height * distortedScale
      const x = this.centerX - (w / 2)
      const y = this.centerY - (h / 2)
      this.ctx.drawImage(img, x, y, w, h)
    }

    drawCentered(this.currentImage, this.scale)
    drawCentered(this.nextImage, this.scale / this.depthFactor)

    this.ctx.globalAlpha = 1.0
  }

  disconnect() {
    window.removeEventListener("resize", this.resizeCanvas.bind(this))
    if (this.animationFrame) cancelAnimationFrame(this.animationFrame)
  }
}
