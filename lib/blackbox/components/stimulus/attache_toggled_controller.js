import { Controller } from "@hotwired/stimulus"
import { AttacheControllerBase } from "./attache_controller_base"

export default class extends AttacheControllerBase {
	static targets = ["panel", "messages", "input", "sendButton", "toolsContainer"]
	
	connect() {
		super.connect()
		this.setupEventListeners()
	}
	
	toggle(event) {
		event.preventDefault()
		
		const isVisible = this.panelTarget.style.display !== 'none'
		
		if (isVisible) {
			this.panelTarget.style.display = 'none'
		} else {
			this.panelTarget.style.display = 'block'
			
			// Load tools if they aren't already loaded
			if (this.hasToolsContainerTarget && this.toolsContainerTarget.children.length === 0) {
				this.loadTools()
			}
			
			// Focus the input field
			if (this.hasInputTarget) {
				setTimeout(() => this.inputTarget.focus(), 100)
			}
			
			// Scroll messages to bottom
			this.scrollToBottom()
		}
	}
	
	pin(event) {
		event.preventDefault()
		
		// Convert to the pinned interface
		const containerEl = this.element
		containerEl.classList.remove('attache-toggled-container')
		containerEl.classList.add('attache-pinned-container')
		
		// Add position class if it doesn't exist
		if (!containerEl.classList.contains('bottom-right')) {
			containerEl.classList.add('bottom-right')
		}
		
		// Change data-controller
		containerEl.setAttribute('data-controller', 'attache-pinned')
		
		// Trigger "connect" on the new controller
		const controllerName = 'attache-pinned'
		const application = this.application
		
		// Disconnect this controller
		this.disconnect()
		
		// Re-register with the new controller
		setTimeout(() => {
			application.register(controllerName, document.querySelector(`[data-controller="${controllerName}"]`))
		}, 0)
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
	
	selectCommonQuestion(event) {
		event.preventDefault()
		
		const question = event.currentTarget.dataset.question
		if (!question) return
		
		// Set the input value to the question
		if (this.hasInputTarget) {
			this.inputTarget.value = question
			this.resizeTextarea()
			
			// Optional: auto-submit the question
			this.sendButtonTarget.click()
		}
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
