import { Controller } from "@hotwired/stimulus"
import { AttacheControllerBase } from "./attache_controller_base"

export default class extends AttacheControllerBase {
	static targets = ["panel", "trigger", "messages", "input", "sendButton", "toolsContainer"]
	
	connect() {
		super.connect()
		this.setupEventListeners()
	}
	
	minimize(event) {
		event.preventDefault()
		this.panelTarget.style.display = 'none'
		this.triggerTarget.style.display = 'flex'
	}
	
	maximize(event) {
		event.preventDefault()
		this.panelTarget.style.display = 'flex'
		this.triggerTarget.style.display = 'none'
		
		// Load tools if they aren't already loaded
		if (this.hasToolsContainerTarget && this.toolsContainerTarget.children.length === 0) {
			this.loadTools()
		}
	}
	
	unpin(event) {
		event.preventDefault()
		
		// Convert to the toggled interface
		const containerEl = this.element
		containerEl.classList.remove('attache-pinned-container')
		containerEl.classList.add('attache-toggled-container')
		
		// Change data-controller
		containerEl.setAttribute('data-controller', 'attache-toggled')
		
		// Trigger "connect" on the new controller
		const controllerName = 'attache-toggled'
		const application = this.application
		
		// Disconnect this controller
		this.disconnect()
		
		// Re-register with the new controller
		setTimeout(() => {
			application.register(controllerName, document.querySelector(`[data-controller="${controllerName}"]`))
		}, 0)
	}
	
	toggleTools(event) {
		event.preventDefault()
		
		const toolsContainer = this.toolsContainerTarget
		const isVisible = toolsContainer.style.display !== 'none'
		
		if (isVisible) {
			toolsContainer.style.display = 'none'
		} else {
			// Load tools if container is empty
			if (toolsContainer.children.length === 0) {
				this.loadTools()
			}
			toolsContainer.style.display = 'block'
		}
	}
	
	sendMessage(event) {
		event.preventDefault()
		
		const form = event.target
		const formData = new FormData(form)
		const message = formData.get('message')
		
		if (!message || message.trim() === '') {
			return
		}
		
		// Add user message to the UI
		this.addUserMessage(message)
		
		// Clear the input
		this.inputTarget.value = ''
		this.inputTarget.style.height = 'auto'
		
		// Show typing indicator
		this.addTypingIndicator()
		
		// Make the API call
		this.submitMessage(formData)
	}
	
	handleKeydown(event) {
		// Submit on Enter (without Shift)
		if (event.key === "Enter" && !event.shiftKey) {
			event.preventDefault()
			this.sendButtonTarget.click()
		}
		
		// Auto-resize textarea
		this.resizeTextarea()
	}
	
	resizeTextarea() {
		const textarea = this.inputTarget
		textarea.style.height = 'auto'
		textarea.style.height = (textarea.scrollHeight) + 'px'
	}
	
	loadTools() {
		if (!this.hasToolsContainerTarget) return
		
		const path = window.location.pathname
		const sessionId = this.element.dataset.sessionId
		const domain = this.element.dataset.domain || 'general'
		
		fetch(`/attache/tools?path=${encodeURIComponent(path)}&domain=${encodeURIComponent(domain)}${sessionId ? `&session_id=${sessionId}` : ''}`, {
			method: 'GET',
			headers: {
				'Accept': 'text/html',
				'X-Requested-With': 'XMLHttpRequest'
			}
		})
		.then(response => response.text())
		.then(html => {
			this.toolsContainerTarget.innerHTML = html
			this.toolsContainerTarget.style.display = 'block'
		})
		.catch(error => {
			console.error('Error loading tools:', error)
		})
	}
	
	setupEventListeners() {
		// Listen for tool usage events
		document.addEventListener('attache:tool-used', (event) => {
			const { toolName, toolParams } = event.detail
			this.handleToolUsage(toolName, toolParams)
		})
		
		// Listen for message updates
		document.addEventListener('attache:message-received', (event) => {
			const { message, isTyping } = event.detail
			
			if (isTyping) {
				this.updateTypingIndicator(message)
			} else {
				this.removeTypingIndicator()
				this.addAssistantMessage(message)
			}
		})
	}
}
