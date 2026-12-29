import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="vidwall--wall"
export default class extends Controller {
  static targets = [
    "grid",
    "columnSlider",
    "columnValue",
    "gapSlider",
    "gapValue",
    "aspectSelect",
    "mediaPool",
    "trimEditor",
    "previewVideo",
    "startOffset",
    "endOffset",
    "trimSlider",
    "trimRange",
    "startHandle",
    "endHandle",
    "playlistCount",
    "selectionDropdown",
    "selectionCount",
    "bulkStartOffset",
    "bulkEndOffset",
    "flowSelect"
  ]

  static values = {
    columns: { type: Number, default: 8 },
    gap: { type: Number, default: 10 },
    aspectRatio: { type: Number, default: 1.777 }
  }

  connect() {
    console.log('Video Wall controller connected')
    
    this.state = {
      screens: [],
      selectedScreens: new Set(),
      selectMode: false,
      editMode: false,
      flowMode: false,
      trimSettings: new Map(),
      currentTrimContainer: null,
      mediaPoolVisible: true,
      loopAll: false,
      playlist: []
    }

    this.initializeGrid()
    this.setupDragAndDrop()
  }

  disconnect() {
    console.log('Video Wall controller disconnected')
  }

  initializeGrid() {
    // Set initial grid properties
    this.updateGridColumns()
    this.updateGridGap()
    this.updateAspectRatio()

    // Add initial empty screens
    for (let i = 0; i < this.columnsValue; i++) {
      this.addScreen()
    }
  }

  // Grid Controls
  updateColumns(event) {
    this.columnsValue = parseInt(event.target.value)
    this.updateGridColumns()
    this.columnValueTarget.textContent = `${this.columnsValue} column${this.columnsValue !== 1 ? 's' : ''}`
  }

  updateGridColumns() {
    this.gridTarget.style.setProperty('--columns', this.columnsValue)
  }

  updateGap(event) {
    this.gapValue = parseInt(event.target.value)
    this.updateGridGap()
    this.gapValueTarget.textContent = `${this.gapValue}px`
  }

  updateGridGap() {
    this.gridTarget.style.setProperty('--grid-gap', `${this.gapValue}px`)
  }

  updateAspectRatio(event) {
    if (event) {
      this.aspectRatioValue = parseFloat(event.target.value)
    }
    this.gridTarget.style.setProperty('--aspect-ratio', this.aspectRatioValue)
  }

  updateGridFlow(event) {
    const flowDirection = event.target.value
    if (flowDirection === 'column') {
      this.gridTarget.style.gridAutoFlow = 'column dense'
      this.gridTarget.style.gridAutoColumns = '1fr'
      this.gridTarget.style.gridTemplateRows = 'repeat(auto-fill, minmax(100px, auto))'
      this.gridTarget.style.gridTemplateColumns = `repeat(${this.columnsValue}, 1fr)`
    } else {
      this.gridTarget.style.gridAutoFlow = 'row'
      this.gridTarget.style.gridAutoColumns = ''
      this.gridTarget.style.gridTemplateRows = ''
      this.gridTarget.style.gridTemplateColumns = `repeat(${this.columnsValue}, 1fr)`
    }
    console.log(`Grid flow set to: ${flowDirection}`)
  }

  // Screen Management
  addScreen() {
    const container = document.createElement('div')
    container.className = 'video-container empty relative bg-base-300 border-2 border-dashed border-base-content/20 rounded-lg overflow-hidden cursor-pointer'
    container.dataset.videoWallTarget = 'container'
    container.innerHTML = `
      <div class="size-controls absolute top-2 right-2 hidden gap-1 z-10">
        <button class="btn btn-xs btn-circle" data-action="click->video-wall#increaseSize">+</button>
        <button class="btn btn-xs btn-circle" data-action="click->video-wall#decreaseSize">-</button>
      </div>
      <video class="w-full h-full object-cover"></video>
    `
    
    container.addEventListener('click', (e) => this.handleContainerClick(e))
    container.addEventListener('dragover', (e) => this.handleDragOver(e))
    container.addEventListener('dragleave', (e) => this.handleDragLeave(e))
    container.addEventListener('drop', (e) => this.handleDrop(e))
    
    this.gridTarget.appendChild(container)
    this.state.screens.push(container)
  }

  removeScreen() {
    if (this.state.screens.length > 1) {
      const lastScreen = this.state.screens.pop()
      lastScreen.remove()
    }
  }

  // View Modes
  setNormalView() {
    this.clearModes()
    this.updateModeButtons('normalView')
  }

  setSelectView() {
    this.clearModes()
    this.state.selectMode = true
    this.updateModeButtons('selectView')
    if (this.hasSelectionMenuTarget) {
      this.selectionMenuTarget.style.display = 'block'
    }
    console.log('Select mode enabled')
  }

  setEditMode() {
    this.clearModes()
    this.state.editMode = true
    this.element.classList.add('edit-mode')
    this.updateModeButtons('editMode')
    console.log('Edit mode enabled - click on videos to trim them')
  }

  setFlowMode() {
    this.clearModes()
    this.state.flowMode = true
    this.gridTarget.classList.add('flow-mode')
    this.updateModeButtons('flowMode')
  }

  sortByAspectRatio() {
    const containers = Array.from(this.gridTarget.querySelectorAll('.video-container'))
    const sorted = containers.sort((a, b) => {
      const videoA = a.querySelector('video')
      const videoB = b.querySelector('video')
      if (!videoA.src || !videoB.src) return 0
      const ratioA = videoA.videoWidth / videoA.videoHeight
      const ratioB = videoB.videoWidth / videoB.videoHeight
      return ratioA - ratioB
    })
    
    this.gridTarget.innerHTML = ''
    sorted.forEach(container => this.gridTarget.appendChild(container))
  }

  clearModes() {
    this.state.selectMode = false
    this.state.editMode = false
    this.state.flowMode = false
    this.element.classList.remove('edit-mode')
    this.gridTarget.classList.remove('flow-mode')
    this.state.selectedScreens.clear()
    this.gridTarget.querySelectorAll('.video-container').forEach(c => {
      c.classList.remove('selected', 'ring-2', 'ring-primary')
    })
    if (this.hasSelectionMenuTarget) {
      this.selectionMenuTarget.style.display = 'none'
    }
    this.updateSelectionDropdown()
  }

  updateModeButtons(activeId) {
    this.element.querySelectorAll('[data-mode-button]').forEach(btn => {
      btn.classList.remove('btn-active')
    })
    const activeBtn = this.element.querySelector(`[data-mode-button="${activeId}"]`)
    if (activeBtn) activeBtn.classList.add('btn-active')
  }

  // Playback Controls
  playAll() {
    this.getTargetVideos().forEach(video => video.play())
  }

  pauseAll() {
    this.getTargetVideos().forEach(video => video.pause())
  }

  muteAll() {
    this.getTargetVideos().forEach(video => {
      video.muted = !video.muted
    })
  }

  loopAll() {
    this.state.loopAll = !this.state.loopAll
    this.getTargetVideos().forEach(video => {
      video.loop = this.state.loopAll
    })
  }

  shuffleAll() {
    const videos = this.getTargetVideos()
    const sources = videos.map(v => v.src).filter(s => s)
    
    // Fisher-Yates shuffle
    for (let i = sources.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [sources[i], sources[j]] = [sources[j], sources[i]]
    }
    
    videos.forEach((video, i) => {
      if (sources[i]) video.src = sources[i]
    })
  }

  showControls() {
    this.getTargetVideos().forEach(video => {
      video.controls = true
    })
  }

  hideControls() {
    this.getTargetVideos().forEach(video => {
      video.controls = false
    })
  }

  getTargetVideos() {
    if (this.state.selectMode && this.state.selectedScreens.size > 0) {
      return Array.from(this.state.selectedScreens)
        .map(container => container.querySelector('video'))
        .filter(v => v)
    }
    return Array.from(this.gridTarget.querySelectorAll('video'))
  }

  // Selection
  handleContainerClick(event) {
    const container = event.currentTarget
    
    console.log('Container clicked', { selectMode: this.state.selectMode, editMode: this.state.editMode })
    
    if (this.state.selectMode) {
      event.preventDefault()
      this.toggleSelection(container)
    } else if (this.state.editMode) {
      event.preventDefault()
      const video = container.querySelector('video')
      if (video && video.src) {
        console.log('Opening trim editor for video')
        this.openTrimEditor(container)
      } else {
        console.log('No video source to edit')
      }
    }
  }

  toggleSelection(container) {
    if (this.state.selectedScreens.has(container)) {
      this.state.selectedScreens.delete(container)
      container.classList.remove('selected', 'ring-2', 'ring-primary')
    } else {
      this.state.selectedScreens.add(container)
      container.classList.add('selected', 'ring-2', 'ring-primary')
    }
    this.updateSelectionDropdown()
  }

  updateSelectionDropdown() {
    const count = this.state.selectedScreens.size
    if (count > 0) {
      if (this.hasSelectionDropdownTarget) {
        this.selectionDropdownTarget.style.display = 'block'
      }
      if (this.hasSelectionCountTarget) {
        this.selectionCountTarget.textContent = count
      }
    } else {
      if (this.hasSelectionDropdownTarget) {
        this.selectionDropdownTarget.style.display = 'none'
      }
    }
  }

  removeSelected() {
    this.state.selectedScreens.forEach(container => {
      const video = container.querySelector('video')
      video.src = ''
      container.classList.remove('selected', 'ring-2', 'ring-primary')
      container.classList.add('empty')
    })
    this.state.selectedScreens.clear()
    this.updateSelectionDropdown()
  }

  // Move operations
  moveToFront() {
    const containers = Array.from(this.state.selectedScreens)
    containers.forEach(container => {
      this.gridTarget.prepend(container)
    })
  }

  moveToBack() {
    const containers = Array.from(this.state.selectedScreens)
    containers.forEach(container => {
      this.gridTarget.append(container)
    })
  }

  moveToPool() {
    // This would move selected videos to a pool area
    // For now, we'll just clear them similar to removeSelected
    this.removeSelected()
  }

  // Aspect Ratio Controls
  setVerticalAspect() {
    this.applyAspectRatioToSelected('aspect-vertical')
  }

  setHorizontalAspect() {
    this.applyAspectRatioToSelected('aspect-horizontal')
  }

  setSquareAspect() {
    this.applyAspectRatioToSelected('aspect-square')
  }

  resetAspect() {
    this.state.selectedScreens.forEach(container => {
      container.classList.remove('aspect-vertical', 'aspect-horizontal', 'aspect-square')
      container.removeAttribute('data-custom-aspect')
    })
  }

  applyAspectRatioToSelected(aspectClass) {
    this.state.selectedScreens.forEach(container => {
      // Remove all aspect classes first
      container.classList.remove('aspect-vertical', 'aspect-horizontal', 'aspect-square')
      // Add the new aspect class
      container.classList.add(aspectClass)
      container.setAttribute('data-custom-aspect', 'true')
    })
  }

  // Bulk Offset Controls
  applyBulkOffset() {
    const startOffset = parseFloat(this.bulkStartOffsetTarget.value) || 1
    const endOffset = parseFloat(this.bulkEndOffsetTarget.value) || 1

    this.state.selectedScreens.forEach(container => {
      const video = container.querySelector('video')
      if (!video || !video.src) return

      // Store trim settings
      this.state.trimSettings.set(video, {
        startOffset: startOffset,
        endOffset: endOffset
      })

      // Apply trim to video
      this.applyTrimToVideo(video)
    })

    console.log(`Applied bulk offset: start=${startOffset}s, end=${endOffset}s to ${this.state.selectedScreens.size} videos`)
  }

  // Drag and Drop
  setupDragAndDrop() {
    // Media pool drag and drop will be handled by individual event listeners
  }

  handleDragOver(event) {
    event.preventDefault()
    event.stopPropagation()
    event.dataTransfer.dropEffect = 'copy'
    event.currentTarget.classList.add('ring-2', 'ring-info')
  }

  handleDragLeave(event) {
    event.currentTarget.classList.remove('ring-2', 'ring-info')
  }

  handleDrop(event) {
    event.preventDefault()
    event.stopPropagation()
    const container = event.currentTarget
    container.classList.remove('ring-2', 'ring-info')
    
    console.log('Drop event triggered', event.dataTransfer.files)
    
    const files = Array.from(event.dataTransfer.files).filter(f => f.type.startsWith('video/'))
    if (files.length === 0) {
      console.warn('No video files dropped')
      return
    }
    
    // Load first file into the dropped container
    const firstFile = files[0]
    console.log('File dropped:', firstFile.name, firstFile.type)
    
    const video = container.querySelector('video')
    video.src = URL.createObjectURL(firstFile)
    video.controls = true
    container.classList.remove('empty')
    console.log('Video loaded successfully')
    
    // Load remaining files into empty containers
    if (files.length > 1) {
      this.loadFilesToEmptyContainers(files.slice(1))
    }
  }

  // Media Pool
  toggleMediaPool() {
    this.state.mediaPoolVisible = !this.state.mediaPoolVisible
    if (this.state.mediaPoolVisible) {
      this.mediaPoolTarget.classList.remove('hidden')
    } else {
      this.mediaPoolTarget.classList.add('hidden')
    }
  }

  handleMediaPoolDragOver(event) {
    event.preventDefault()
    event.stopPropagation()
    event.dataTransfer.dropEffect = 'copy'
  }

  handleMediaPoolDragLeave(event) {
    // Optional: Add visual feedback
  }

  handleMediaPoolDrop(event) {
    event.preventDefault()
    event.stopPropagation()
    
    console.log('Media pool drop event triggered', event.dataTransfer.files)
    
    const files = Array.from(event.dataTransfer.files).filter(f => f.type.startsWith('video/'))
    if (files.length === 0) {
      console.warn('No video files dropped')
      return
    }
    
    console.log(`Processing ${files.length} video file(s)`)
    this.loadFilesToEmptyContainers(files)
  }

  // Helper method to load multiple files into empty containers
  loadFilesToEmptyContainers(files) {
    files.forEach(file => {
      // Find first empty container
      let emptyContainer = this.gridTarget.querySelector('.video-container.empty')
      
      if (!emptyContainer) {
        console.log('No empty containers available, adding new screen')
        this.addScreen()
        emptyContainer = this.state.screens[this.state.screens.length - 1]
      }
      
      console.log('Loading file to container:', file.name, file.type)
      const video = emptyContainer.querySelector('video')
      video.src = URL.createObjectURL(file)
      video.controls = true
      emptyContainer.classList.remove('empty')
    })
  }

  // Trim Editor
  openTrimEditor(container) {
    this.state.currentTrimContainer = container
    const video = container.querySelector('video')
    
    if (!video.src) return
    
    // Get existing trim settings or default to 0
    const settings = this.state.trimSettings.get(video) || { startOffset: 0, endOffset: 0 }
    
    this.previewVideoTarget.src = video.src
    this.startOffsetTarget.value = settings.startOffset
    this.endOffsetTarget.value = settings.endOffset
    
    // Wait for video to load metadata
    this.previewVideoTarget.addEventListener('loadedmetadata', () => {
      this.updateTrimSlider()
      this.previewVideoTarget.currentTime = settings.startOffset
    }, { once: true })
    
    this.trimEditorTarget.classList.remove('hidden')
    this.trimEditorTarget.classList.add('flex')
    
    // Setup trim slider dragging
    this.setupTrimSliderDragging()
  }

  closeTrimEditor() {
    this.trimEditorTarget.classList.add('hidden')
    this.trimEditorTarget.classList.remove('flex')
    this.previewVideoTarget.pause()
    this.previewVideoTarget.src = ''
    this.state.currentTrimContainer = null
  }

  setStart() {
    const currentTime = this.previewVideoTarget.currentTime
    this.startOffsetTarget.value = currentTime.toFixed(1)
    this.updateTrimSlider()
  }

  setEnd() {
    const duration = this.previewVideoTarget.duration
    const currentTime = this.previewVideoTarget.currentTime
    this.endOffsetTarget.value = (duration - currentTime).toFixed(1)
    this.updateTrimSlider()
  }

  resetTrims() {
    this.startOffsetTarget.value = 0
    this.endOffsetTarget.value = 0
    this.updateTrimSlider()
  }

  previewTrim() {
    const startOffset = parseFloat(this.startOffsetTarget.value) || 0
    const endOffset = parseFloat(this.endOffsetTarget.value) || 0
    
    this.previewVideoTarget.currentTime = startOffset
    
    // Setup timeupdate listener to pause at end point
    const checkTime = () => {
      const endTime = this.previewVideoTarget.duration - endOffset
      if (this.previewVideoTarget.currentTime >= endTime) {
        this.previewVideoTarget.pause()
        this.previewVideoTarget.removeEventListener('timeupdate', checkTime)
      }
    }
    
    this.previewVideoTarget.addEventListener('timeupdate', checkTime)
    this.previewVideoTarget.play()
  }

  applyTrim() {
    if (!this.state.currentTrimContainer) return
    
    const startOffset = parseFloat(this.startOffsetTarget.value) || 0
    const endOffset = parseFloat(this.endOffsetTarget.value) || 0
    const video = this.state.currentTrimContainer.querySelector('video')
    
    if (!video || !video.src) return
    
    // Store trim settings
    this.state.trimSettings.set(video, {
      startOffset: startOffset,
      endOffset: endOffset
    })
    
    // Apply trim to video
    this.applyTrimToVideo(video)
    
    console.log('Trim applied:', { startOffset, endOffset })
    this.closeTrimEditor()
  }

  // Storage
  exportLayout() {
    const layout = {
      columns: this.columnsValue,
      gap: this.gapValue,
      aspectRatio: this.aspectRatioValue,
      screens: this.state.screens.map(container => {
        const video = container.querySelector('video')
        return {
          src: video.src,
          trimSettings: this.state.trimSettings.get(container)
        }
      })
    }
    
    const blob = new Blob([JSON.stringify(layout, null, 2)], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `videowall-layout-${Date.now()}.json`
    a.click()
  }

  importLayout(event) {
    const file = event.target.files[0]
    if (!file) return
    
    const reader = new FileReader()
    reader.onload = (e) => {
      try {
        const layout = JSON.parse(e.target.result)
        
        // Clear existing screens
        this.state.screens.forEach(s => s.remove())
        this.state.screens = []
        
        // Apply layout settings
        this.columnsValue = layout.columns
        this.gapValue = layout.gap
        this.aspectRatioValue = layout.aspectRatio
        
        this.updateGridColumns()
        this.updateGridGap()
        this.updateAspectRatio()
        
        // Recreate screens
        layout.screens.forEach(screenData => {
          this.addScreen()
          const container = this.state.screens[this.state.screens.length - 1]
          const video = container.querySelector('video')
          
          if (screenData.src) {
            video.src = screenData.src
            video.controls = true
            container.classList.remove('empty')
          }
          
          if (screenData.trimSettings) {
            this.state.trimSettings.set(container, screenData.trimSettings)
          }
        })
      } catch (error) {
        console.error('Error importing layout:', error)
        alert('Error importing layout file')
      }
    }
    reader.readAsText(file)
  }

  // Apply trim settings to a video
  applyTrimToVideo(video) {
    if (!this.state.trimSettings.has(video)) return
    
    const settings = this.state.trimSettings.get(video)
    const startOffset = settings.startOffset
    const endOffset = settings.endOffset
    
    // Remove any existing event listeners
    const oldCheckTime = video._trimCheckTime
    const oldEnforceTrims = video._trimEnforceTrims
    if (oldCheckTime) video.removeEventListener('timeupdate', oldCheckTime)
    if (oldEnforceTrims) video.removeEventListener('seeking', oldEnforceTrims)
    
    // Set initial time to start offset
    video.currentTime = startOffset
    
    // Add timeupdate event to handle end offset
    const checkEndTime = () => {
      if (!this.state.trimSettings.has(video)) {
        video.removeEventListener('timeupdate', checkEndTime)
        return
      }
      
      const currentSettings = this.state.trimSettings.get(video)
      const endTime = video.duration - currentSettings.endOffset
      
      if (video.currentTime >= endTime) {
        video.pause()
        if (video.loop) {
          video.currentTime = currentSettings.startOffset
          video.play().catch(error => console.log('Loop playback failed:', error))
        }
      }
    }
    
    // Add seeking event to prevent seeking outside trim bounds
    const enforceTrims = () => {
      if (!this.state.trimSettings.has(video)) {
        video.removeEventListener('seeking', enforceTrims)
        return
      }
      
      const currentSettings = this.state.trimSettings.get(video)
      const startTime = currentSettings.startOffset
      const endTime = video.duration - currentSettings.endOffset
      
      if (video.currentTime < startTime) {
        video.currentTime = startTime
      } else if (video.currentTime > endTime) {
        video.currentTime = endTime
      }
    }
    
    video._trimCheckTime = checkEndTime
    video._trimEnforceTrims = enforceTrims
    
    video.addEventListener('timeupdate', checkEndTime)
    video.addEventListener('seeking', enforceTrims)
  }

  // Update trim slider UI
  updateTrimSlider() {
    if (!this.previewVideoTarget.duration) return
    
    const duration = this.previewVideoTarget.duration
    const startOffset = parseFloat(this.startOffsetTarget.value) || 0
    const endOffset = parseFloat(this.endOffsetTarget.value) || 0
    
    // Calculate positions as percentages
    const startPos = (startOffset / duration) * 100
    const endPos = ((duration - endOffset) / duration) * 100
    
    // Update handle positions
    this.startHandleTarget.style.left = `${startPos}%`
    this.endHandleTarget.style.left = `${endPos}%`
    
    // Update range
    this.trimRangeTarget.style.left = `${startPos}%`
    this.trimRangeTarget.style.width = `${Math.max(0, endPos - startPos)}%`
  }

  // Setup trim slider dragging
  setupTrimSliderDragging() {
    let isDragging = false
    let dragType = null
    
    const startDrag = (e, type) => {
      isDragging = true
      dragType = type
      e.preventDefault()
      document.addEventListener('mousemove', onMouseMove)
      document.addEventListener('mouseup', onMouseUp)
    }
    
    const onMouseMove = (e) => {
      if (!isDragging || !this.previewVideoTarget.duration) return
      
      const rect = this.trimSliderTarget.getBoundingClientRect()
      const duration = this.previewVideoTarget.duration
      
      // Calculate position within slider (0 to 1)
      let pos = (e.clientX - rect.left) / rect.width
      pos = Math.max(0, Math.min(pos, 1))
      
      // Convert to seconds
      const timePos = pos * duration
      
      if (dragType === 'start') {
        this.startOffsetTarget.value = timePos.toFixed(1)
      } else if (dragType === 'end') {
        this.endOffsetTarget.value = (duration - timePos).toFixed(1)
      }
      
      this.updateTrimSlider()
    }
    
    const onMouseUp = () => {
      isDragging = false
      dragType = null
      document.removeEventListener('mousemove', onMouseMove)
      document.removeEventListener('mouseup', onMouseUp)
    }
    
    // Remove old listeners if they exist
    if (this._startHandleListener) {
      this.startHandleTarget.removeEventListener('mousedown', this._startHandleListener)
    }
    if (this._endHandleListener) {
      this.endHandleTarget.removeEventListener('mousedown', this._endHandleListener)
    }
    
    // Add new listeners
    this._startHandleListener = (e) => startDrag(e, 'start')
    this._endHandleListener = (e) => startDrag(e, 'end')
    
    this.startHandleTarget.addEventListener('mousedown', this._startHandleListener)
    this.endHandleTarget.addEventListener('mousedown', this._endHandleListener)
    
    // Also update slider when inputs change
    this.startOffsetTarget.addEventListener('input', () => this.updateTrimSlider())
    this.endOffsetTarget.addEventListener('input', () => this.updateTrimSlider())
  }

  // Flow mode size controls
  increaseSize(event) {
    const container = event.target.closest('.video-container')
    const currentSpan = parseInt(container.style.getPropertyValue('--span-size') || '1')
    const newSpan = Math.min(currentSpan + 1, this.columnsValue)
    container.style.setProperty('--span-size', newSpan)
  }

  decreaseSize(event) {
    const container = event.target.closest('.video-container')
    const currentSpan = parseInt(container.style.getPropertyValue('--span-size') || '1')
    const newSpan = Math.max(currentSpan - 1, 1)
    container.style.setProperty('--span-size', newSpan)
  }
}
