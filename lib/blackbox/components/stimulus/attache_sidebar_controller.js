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
		this.panelTarget.classList.toggle("expanded")
		
		// Load tools if they aren't already loaded and panel is now expanded
		if (this.panelTarget.classList.contains("expanded") && 
			this.hasToolsContainerTarget && 
			this.toolsContainerTarget.children.length === 0) {
			this.loadTools()
		}
	}
	
	expand(event) {
		event.preventDefault()
		
		// Store current messages for transfer to full view
		const currentMessages = Array.from(this.messagesTarget.children).map(msg => msg.outerHTML)
		
		// Store in sessionStorage for the full view to retrieve
		sessionStorage.setItem('attache_transferred_messages', JSON.stringify(currentMessages))
		sessionStorage.setItem('attache_current_path', window.location.pathname)
		
		// Redirect to full Attache view
		window.location.href = this.getAttacheFullViewPath()
	}
	
	getAttacheFullViewPath() {
		const domain = this.element.dataset.domain || 'general'
		const sessionId = this.element.dataset.sessionId
		
		let path = `/attache/sessions/${sessionId || 'new'}`
		if (domain && domain !== 'general') {
			path += `?domain=${encodeURIComponent(domain)}`
		}
		
		return path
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
