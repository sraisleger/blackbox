import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="vidwall--masonry"
export default class extends Controller {
  static targets = [
    "grid",
    "columnSlider",
    "columnValue",
    "gapSlider",
    "gapValue",
    "mediaPool",
    "aspectModal",
    "modalPreview",
    "detectedInfo",
    "customAspect",
    "selectionDropdown",
    "selectionCount"
  ]

  static values = {
    columns: { type: Number, default: 4 },
    gap: { type: Number, default: 12 }
  }

  connect() {
    console.log('Masonry Video Wall controller connected')
    
    this.state = {
      videos: [],
      resequenceMode: false,
      selectMode: false,
      selectedVideos: new Set(),
      draggedElement: null,
      currentModalVideo: null,
      videoMetadata: new Map(),
      loopAll: false
    }

    this.initializeGrid()
    this.setupDragAndDrop()
    
    // Debug: Log initial column value
    console.log('Initial columns value:', this.columnsValue)
    console.log('Grid element:', this.gridTarget)
    console.log('CSS variable:', this.gridTarget.style.getPropertyValue('--masonry-columns'))
  }

  disconnect() {
    console.log('Masonry Video Wall controller disconnected')
  }

  initializeGrid() {
    this.updateGridColumns()
    this.updateGridGap()
    
    // Add one initial empty video slot
    this.addVideo()
  }

  // Grid Controls
  updateColumns(event) {
    this.columnsValue = parseInt(event.target.value)
    this.updateGridColumns()
    this.columnValueTarget.textContent = `${this.columnsValue} column${this.columnsValue !== 1 ? 's' : ''}`
  }

  updateGridColumns() {
    this.gridTarget.style.columnCount = this.columnsValue
    console.log('Updated columns to:', this.columnsValue)
  }

  updateGap(event) {
    this.gapValue = parseInt(event.target.value)
    this.updateGridGap()
    this.gapValueTarget.textContent = `${this.gapValue}px`
  }

  updateGridGap() {
    this.gridTarget.style.columnGap = `${this.gapValue}px`
  }

  // Video Management
  addVideo() {
    const container = document.createElement('div')
    container.className = 'masonry-item-inline empty cursor-pointer transition-all duration-200'
    container.dataset.videoId = `video-${Date.now()}-${Math.random()}`
    
    container.innerHTML = `
      <div class="drag-handle absolute top-2 left-2 z-10 opacity-0 cursor-move hidden">
        <svg class="w-5 h-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 8h16M4 16h16"></path>
        </svg>
      </div>
      <video class="w-full h-full object-cover"></video>
      <div class="video-info absolute bottom-0 left-0 right-0 bg-gradient-to-t from-black/70 to-transparent p-2 text-xs text-white opacity-0 hover:opacity-100 transition-opacity">
        <div class="aspect-info">Aspect: <span class="font-semibold">Auto</span></div>
      </div>
    `
    
    // Add click listener for selection
    container.addEventListener('click', (e) => this.handleContainerClick(e))
    
    container.addEventListener('dragover', (e) => this.handleContainerDragOver(e))
    container.addEventListener('dragleave', (e) => this.handleContainerDragLeave(e))
    container.addEventListener('drop', (e) => this.handleContainerDrop(e))
    
    this.gridTarget.appendChild(container)
    this.state.videos.push(container)
    
    return container
  }

  handleContainerClick(event) {
    if (!this.state.selectMode) return
    
    const container = event.currentTarget
    this.toggleSelection(container)
  }

  toggleSelection(container) {
    if (this.state.selectedVideos.has(container)) {
      this.state.selectedVideos.delete(container)
      container.classList.remove('ring-4', 'ring-primary')
    } else {
      this.state.selectedVideos.add(container)
      container.classList.add('ring-4', 'ring-primary')
    }
    this.updateSelectionCount()
  }

  updateSelectionCount() {
    const count = this.state.selectedVideos.size
    if (this.hasSelectionCountTarget) {
      this.selectionCountTarget.textContent = count
    }
    
    // Show/hide selection dropdown
    if (this.hasSelectionDropdownTarget) {
      if (count > 0) {
        this.selectionDropdownTarget.style.display = 'block'
      } else {
        this.selectionDropdownTarget.style.display = 'none'
      }
    }
  }

  removeSelected() {
    this.state.selectedVideos.forEach(container => {
      const video = container.querySelector('video')
      if (video.src) {
        URL.revokeObjectURL(video.src)
      }
      
      const index = this.state.videos.indexOf(container)
      if (index > -1) {
        this.state.videos.splice(index, 1)
      }
      
      this.state.videoMetadata.delete(container)
      container.remove()
    })
    
    this.state.selectedVideos.clear()
    this.updateSelectionCount()
  }

  // View Modes
  setNormalView() {
    this.clearAllModes()
    this.updateModeButtons('normalView')
  }

  setSelectMode() {
    this.clearAllModes()
    this.state.selectMode = true
    this.updateModeButtons('selectView')
    console.log('Select mode enabled - click videos to select them')
  }

  setResequenceMode() {
    this.clearAllModes()
    this.state.resequenceMode = true
    this.updateModeButtons('resequenceView')
    this.gridTarget.querySelectorAll('.drag-handle').forEach(handle => {
      handle.classList.remove('hidden')
      handle.style.opacity = '1'
    })
    this.gridTarget.querySelectorAll('.masonry-item-inline').forEach(item => {
      item.draggable = true
      item.classList.add('cursor-move')
    })
    console.log('Resequence mode enabled - drag videos to reorder')
  }

  clearAllModes() {
    this.state.resequenceMode = false
    this.state.selectMode = false
    
    // Clear selections
    this.state.selectedVideos.forEach(container => {
      container.classList.remove('ring-4', 'ring-primary')
    })
    this.state.selectedVideos.clear()
    this.updateSelectionCount()
    
    // Hide drag handles
    this.gridTarget.querySelectorAll('.drag-handle').forEach(handle => {
      handle.classList.add('hidden')
      handle.style.opacity = '0'
    })
    
    // Disable dragging
    this.gridTarget.querySelectorAll('.masonry-item-inline').forEach(item => {
      item.draggable = false
      item.classList.remove('cursor-move')
    })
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
    this.getAllVideos().forEach(video => video.play())
  }

  pauseAll() {
    this.getAllVideos().forEach(video => video.pause())
  }

  muteAll() {
    this.getAllVideos().forEach(video => {
      video.muted = !video.muted
    })
  }

  loopAll() {
    this.state.loopAll = !this.state.loopAll
    this.getAllVideos().forEach(video => {
      video.loop = this.state.loopAll
    })
  }

  showControls() {
    this.getAllVideos().forEach(video => {
      video.controls = true
    })
  }

  hideControls() {
    this.getAllVideos().forEach(video => {
      video.controls = false
    })
  }

  getAllVideos() {
    return Array.from(this.gridTarget.querySelectorAll('video')).filter(v => v.src)
  }

  // Drag and Drop for Files
  setupDragAndDrop() {
    // Setup resequencing drag and drop
    this.gridTarget.addEventListener('dragstart', (e) => this.handleResequenceDragStart(e))
    this.gridTarget.addEventListener('dragend', (e) => this.handleResequenceDragEnd(e))
    this.gridTarget.addEventListener('dragover', (e) => this.handleResequenceDragOver(e))
    this.gridTarget.addEventListener('drop', (e) => this.handleResequenceDrop(e))
  }

  handleContainerDragOver(event) {
    if (this.state.resequenceMode) return
    
    event.preventDefault()
    event.stopPropagation()
    event.dataTransfer.dropEffect = 'copy'
    event.currentTarget.classList.add('ring-2', 'ring-info')
  }

  handleContainerDragLeave(event) {
    event.currentTarget.classList.remove('ring-2', 'ring-info')
  }

  handleContainerDrop(event) {
    if (this.state.resequenceMode) return
    
    event.preventDefault()
    event.stopPropagation()
    const container = event.currentTarget
    container.classList.remove('ring-2', 'ring-info')
    
    const files = Array.from(event.dataTransfer.files).filter(f => f.type.startsWith('video/'))
    if (files.length === 0) {
      console.warn('No video files dropped')
      return
    }
    
    // Load first file into the dropped container
    this.loadVideoToContainer(files[0], container)
    
    // Load remaining files into empty containers
    if (files.length > 1) {
      this.loadFilesToEmptyContainers(files.slice(1))
    }
  }

  loadVideoToContainer(file, container) {
    const video = container.querySelector('video')
    const url = URL.createObjectURL(file)
    
    video.src = url
    video.controls = true
    container.classList.remove('empty')
    container.classList.add('group')
    
    // Wait for metadata to load and detect aspect ratio
    video.addEventListener('loadedmetadata', () => {
      this.detectAndApplyAspectRatio(container, video)
    }, { once: true })
    
    console.log('Video loaded:', file.name)
  }

  detectAndApplyAspectRatio(container, video) {
    const width = video.videoWidth
    const height = video.videoHeight
    const aspectRatio = width / height
    
    let orientation = 'landscape'
    let detectedAspect = aspectRatio
    
    // Determine orientation based on aspect ratio
    // Portrait: height > width (aspect < 1)
    // Square: roughly equal (0.9 <= aspect <= 1.1)
    // Landscape: width > height (aspect > 1)
    if (aspectRatio < 0.9) {
      orientation = 'portrait'
    } else if (aspectRatio >= 0.9 && aspectRatio <= 1.1) {
      orientation = 'square'
    } else {
      orientation = 'landscape'
    }
    
    // Store metadata
    this.state.videoMetadata.set(container, {
      width,
      height,
      aspectRatio,
      orientation,
      customAspect: null
    })
    
    // Apply aspect ratio to container
    this.applyAspectRatioToContainer(container, orientation, detectedAspect)
    
    // Update info display
    this.updateVideoInfo(container)
    
    console.log(`Video metadata detected: ${width}x${height}, aspect: ${aspectRatio.toFixed(2)}, orientation: ${orientation}`)
  }

  applyAspectRatioToContainer(container, orientation, aspectRatio) {
    // Remove existing aspect classes
    container.classList.remove('masonry-portrait-inline', 'masonry-landscape-inline', 'masonry-square-inline')
    
    // Apply orientation class
    if (orientation === 'portrait') {
      container.classList.add('masonry-portrait-inline')
    } else if (orientation === 'square') {
      container.classList.add('masonry-square-inline')
    } else {
      container.classList.add('masonry-landscape-inline')
    }
    
    // Set custom aspect ratio CSS variable
    container.style.setProperty('--video-aspect', aspectRatio)
  }

  updateVideoInfo(container) {
    const metadata = this.state.videoMetadata.get(container)
    if (!metadata) return
    
    const infoElement = container.querySelector('.aspect-info span')
    if (infoElement) {
      const displayAspect = metadata.customAspect || metadata.orientation
      infoElement.textContent = displayAspect.charAt(0).toUpperCase() + displayAspect.slice(1)
    }
  }

  // Media Pool
  toggleMediaPool() {
    if (this.mediaPoolTarget.classList.contains('hidden')) {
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
    
    const files = Array.from(event.dataTransfer.files).filter(f => f.type.startsWith('video/'))
    if (files.length === 0) {
      console.warn('No video files dropped')
      return
    }
    
    console.log(`Processing ${files.length} video file(s)`)
    this.loadFilesToEmptyContainers(files)
  }

  loadFilesToEmptyContainers(files) {
    files.forEach(file => {
      let emptyContainer = this.gridTarget.querySelector('.masonry-item.empty')
      
      if (!emptyContainer) {
        console.log('No empty containers available, adding new video slot')
        emptyContainer = this.addVideo()
      }
      
      this.loadVideoToContainer(file, emptyContainer)
    })
  }

  // Aspect Ratio Override Modal
  changeAspectSelected() {
    if (this.state.selectedVideos.size === 0) return
    
    // Use first selected video for modal
    const container = Array.from(this.state.selectedVideos)[0]
    const video = container.querySelector('video')
    
    if (!video.src) {
      console.warn('No video loaded in selected container')
      return
    }
    
    this.state.currentModalVideo = container
    
    // Load video into modal preview
    this.modalPreviewTarget.src = video.src
    
    // Display detected metadata
    const metadata = this.state.videoMetadata.get(container)
    if (metadata) {
      this.detectedInfoTarget.textContent = `${metadata.width}x${metadata.height} (${metadata.orientation}, ${metadata.aspectRatio.toFixed(2)})`
    }
    
    // Show modal
    this.aspectModalTarget.classList.add('modal-open')
  }

  closeAspectModal() {
    this.aspectModalTarget.classList.remove('modal-open')
    this.modalPreviewTarget.pause()
    this.state.currentModalVideo = null
  }

  setModalAspect(event) {
    const aspectType = event.currentTarget.dataset.aspect
    
    // Highlight selected button
    this.aspectModalTarget.querySelectorAll('[data-aspect]').forEach(btn => {
      btn.classList.remove('btn-active')
    })
    event.currentTarget.classList.add('btn-active')
    
    // Store selection
    this.state.selectedAspect = aspectType
  }

  applyCustomAspect() {
    const customValue = parseFloat(this.customAspectTarget.value)
    if (customValue && customValue > 0) {
      this.state.selectedAspect = 'custom'
      this.state.customAspectValue = customValue
    }
  }

  applyAspectOverride() {
    if (!this.state.currentModalVideo) return
    
    const container = this.state.currentModalVideo
    const metadata = this.state.videoMetadata.get(container)
    
    if (!metadata) return
    
    let newOrientation = metadata.orientation
    let newAspect = metadata.aspectRatio
    
    switch (this.state.selectedAspect) {
      case 'auto':
        newOrientation = metadata.orientation
        newAspect = metadata.aspectRatio
        metadata.customAspect = null
        break
      case 'portrait':
        newOrientation = 'portrait'
        newAspect = 9 / 16
        metadata.customAspect = 'portrait'
        break
      case 'landscape':
        newOrientation = 'landscape'
        newAspect = 16 / 9
        metadata.customAspect = 'landscape'
        break
      case 'square':
        newOrientation = 'square'
        newAspect = 1
        metadata.customAspect = 'square'
        break
      case 'custom':
        newOrientation = 'custom'
        newAspect = this.state.customAspectValue || metadata.aspectRatio
        metadata.customAspect = `custom (${newAspect.toFixed(2)})`
        break
    }
    
    this.applyAspectRatioToContainer(container, newOrientation, newAspect)
    this.updateVideoInfo(container)
    this.closeAspectModal()
    
    console.log(`Applied aspect override: ${newOrientation} (${newAspect.toFixed(2)})`)
  }

  // Resequencing Drag and Drop
  handleResequenceDragStart(event) {
    if (!this.state.resequenceMode) return
    
    const item = event.target.closest('.masonry-item-inline')
    if (!item) return
    
    this.state.draggedElement = item
    item.classList.add('dragging')
    item.style.opacity = '0.5'
    event.dataTransfer.effectAllowed = 'move'
    event.dataTransfer.setData('text/html', item.innerHTML)
  }

  handleResequenceDragEnd(event) {
    if (!this.state.resequenceMode) return
    
    const item = event.target.closest('.masonry-item-inline')
    if (item) {
      item.classList.remove('dragging')
      item.style.opacity = '1'
    }
    
    // Remove all drop indicators
    this.gridTarget.querySelectorAll('.masonry-item-inline').forEach(el => {
      el.classList.remove('drop-before', 'drop-after')
    })
  }

  handleResequenceDragOver(event) {
    if (!this.state.resequenceMode || !this.state.draggedElement) return
    
    event.preventDefault()
    event.dataTransfer.dropEffect = 'move'
    
    const afterElement = this.getDragAfterElement(event.clientX, event.clientY)
    const draggable = this.state.draggedElement
    
    if (afterElement == null) {
      this.gridTarget.appendChild(draggable)
    } else {
      this.gridTarget.insertBefore(draggable, afterElement)
    }
  }

  handleResequenceDrop(event) {
    if (!this.state.resequenceMode) return
    event.preventDefault()
  }

  getDragAfterElement(x, y) {
    const draggableElements = [...this.gridTarget.querySelectorAll('.masonry-item-inline:not(.dragging)')]
    
    return draggableElements.reduce((closest, child) => {
      const box = child.getBoundingClientRect()
      const offsetX = x - box.left - box.width / 2
      const offsetY = y - box.top - box.height / 2
      const offset = Math.sqrt(offsetX * offsetX + offsetY * offsetY)
      
      if (offset < closest.offset) {
        return { offset: offset, element: child }
      } else {
        return closest
      }
    }, { offset: Number.POSITIVE_INFINITY }).element
  }

  // Export/Import
  exportLayout() {
    const layout = {
      columns: this.columnsValue,
      gap: this.gapValue,
      videos: this.state.videos.map(container => {
        const video = container.querySelector('video')
        const metadata = this.state.videoMetadata.get(container)
        return {
          src: video.src,
          metadata: metadata ? {
            width: metadata.width,
            height: metadata.height,
            aspectRatio: metadata.aspectRatio,
            orientation: metadata.orientation,
            customAspect: metadata.customAspect
          } : null
        }
      })
    }
    
    const blob = new Blob([JSON.stringify(layout, null, 2)], { type: 'application/json' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `masonry-layout-${Date.now()}.json`
    a.click()
    URL.revokeObjectURL(url)
  }

  importLayout(event) {
    const file = event.target.files[0]
    if (!file) return
    
    const reader = new FileReader()
    reader.onload = (e) => {
      try {
        const layout = JSON.parse(e.target.result)
        
        // Clear existing videos
        this.state.videos.forEach(v => v.remove())
        this.state.videos = []
        this.state.videoMetadata.clear()
        
        // Apply layout settings
        this.columnsValue = layout.columns
        this.gapValue = layout.gap
        
        this.updateGridColumns()
        this.updateGridGap()
        
        // Recreate videos
        layout.videos.forEach(videoData => {
          const container = this.addVideo()
          const video = container.querySelector('video')
          
          if (videoData.src) {
            video.src = videoData.src
            video.controls = true
            container.classList.remove('empty')
            container.classList.add('group')
            
            if (videoData.metadata) {
              this.state.videoMetadata.set(container, videoData.metadata)
              this.applyAspectRatioToContainer(
                container,
                videoData.metadata.orientation,
                videoData.metadata.aspectRatio
              )
              this.updateVideoInfo(container)
            }
          }
        })
        
        console.log('Layout imported successfully')
      } catch (error) {
        console.error('Error importing layout:', error)
        alert('Error importing layout file')
      }
    }
    reader.readAsText(file)
  }
}
