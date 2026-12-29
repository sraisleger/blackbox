import { Controller } from "@hotwired/stimulus"

export class AttacheControllerBase extends Controller {
	connect() {
		// Initialize message history if not already done
		this.messageHistory = []
	}
	
	addUserMessage(message) {
		const timestamp = new Date().toLocaleTimeString()
		const messageHtml = `
			<div class="attache-message user-message">
				<div class="attache-message-header">
					<span class="message-sender">You</span>
					<span class="message-timestamp">${timestamp}</span>
				</div>
				<div class="attache-message-content">
					<p>${this.escapeHtml(message)}</p>
				</div>
			</div>
		`
		
		this.messagesTarget.insertAdjacentHTML('beforeend', messageHtml)
		this.scrollToBottom()
		
		// Add to message history
		this.messageHistory.push({
			role: 'user',
			content: message,
			timestamp: timestamp
		})
	}
	
	addAssistantMessage(message) {
		const timestamp = new Date().toLocaleTimeString()
		
		// Check if message is an object with content and tools
		let messageContent = message
		let toolsHtml = ''
		
		if (typeof message === 'object') {
			messageContent = message.content || ''
			
			// Generate HTML for tool usages if present
			if (message.tools && message.tools.length > 0) {
				toolsHtml = this.generateToolsHtml(message.tools)
			}
		}
		
		// Process markdown if message is markdown
		const processedContent = this.processMessageContent(messageContent)
		
		const messageHtml = `
			<div class="attache-message assistant-message">
				<div class="attache-message-header">
					<span class="message-sender">Assistant</span>
					<span class="message-timestamp">${timestamp}</span>
				</div>
				<div class="attache-message-content">
					${processedContent}
					${toolsHtml}
				</div>
			</div>
		`
		
		this.messagesTarget.insertAdjacentHTML('beforeend', messageHtml)
		this.scrollToBottom()
		
		// Add to message history
		this.messageHistory.push({
			role: 'assistant',
			content: messageContent,
			timestamp: timestamp,
			tools: message.tools || []
		})
		
		// Initialize any code blocks
		this.initializeCodeBlocks()
	}
	
	addTypingIndicator() {
		const typingHtml = `
			<div class="attache-message assistant-message typing-indicator" id="typing-indicator">
				<div class="attache-message-header">
					<span class="message-sender">Assistant</span>
					<span class="message-timestamp">${new Date().toLocaleTimeString()}</span>
				</div>
				<div class="attache-message-content">
					<div class="typing-dots">
						<span class="dot"></span>
						<span class="dot"></span>
						<span class="dot"></span>
					</div>
				</div>
			</div>
		`
		
		this.messagesTarget.insertAdjacentHTML('beforeend', typingHtml)
		this.scrollToBottom()
	}
	
	updateTypingIndicator(partialContent) {
		const indicator = document.getElementById('typing-indicator')
		if (indicator) {
			const contentDiv = indicator.querySelector('.attache-message-content')
			if (contentDiv) {
				contentDiv.innerHTML = `
					<div class="typing-content">${this.processMessageContent(partialContent)}</div>
					<div class="typing-dots">
						<span class="dot"></span>
						<span class="dot"></span>
						<span class="dot"></span>
					</div>
				`
			}
		}
	}
	
	removeTypingIndicator() {
		const indicator = document.getElementById('typing-indicator')
		if (indicator) {
			indicator.remove()
		}
	}
	
	submitMessage(formData) {
		fetch('/attache/messages', {
			method: 'POST',
			body: formData,
			headers: {
				'X-Requested-With': 'XMLHttpRequest'
			}
		})
		.then(response => {
			if (response.ok) {
				return response.json()
			}
			throw new Error('Network response was not ok')
		})
		.then(data => {
			this.removeTypingIndicator()
			this.addAssistantMessage(data)
			
			// Update session ID if provided
			if (data.session_id) {
				this.element.dataset.sessionId = data.session_id
			}
		})
		.catch(error => {
			console.error('Error:', error)
			this.removeTypingIndicator()
			this.addAssistantMessage("Sorry, there was an error processing your message. Please try again.")
		})
	}
	
	handleToolUsage(toolName, toolParams) {
		const sessionId = this.element.dataset.sessionId
		const path = window.location.pathname
		
		fetch('/attache/tool', {
			method: 'POST',
			headers: {
				'Content-Type': 'application/json',
				'X-Requested-With': 'XMLHttpRequest'
			},
			body: JSON.stringify({
				tool_name: toolName,
				tool_params: toolParams,
				session_id: sessionId,
				path: path
			})
		})
		.then(response => response.json())
		.then(data => {
			// Show the tool result in the UI
			if (data.result) {
				const toolResultHtml = `
					<div class="attache-tool-result">
						<div class="tool-header">
							<span class="tool-name">${toolName}</span>
							<span class="tool-timestamp">${new Date().toLocaleTimeString()}</span>
						</div>
						<div class="tool-content">
							<pre>${this.escapeHtml(JSON.stringify(data.result, null, 2))}</pre>
						</div>
					</div>
				`
				
				this.messagesTarget.insertAdjacentHTML('beforeend', toolResultHtml)
				this.scrollToBottom()
			}
			
			// If there's a follow-up message from the assistant
			if (data.message) {
				this.addAssistantMessage(data.message)
			}
		})
		.catch(error => {
			console.error('Tool usage error:', error)
			this.addAssistantMessage(`Error using tool "${toolName}". Please try again.`)
		})
	}
	
	generateToolsHtml(tools) {
		if (!tools || tools.length === 0) return ''
		
		let html = '<div class="attache-tool-suggestions">'
		html += '<h4>Suggested Tools:</h4><div class="tool-buttons">'
		
		tools.forEach(tool => {
			html += `
				<button class="tool-button" 
					data-tool-name="${this.escapeHtml(tool.name)}" 
					data-action="click->attache-base#useTool"
					${tool.params ? `data-tool-params='${JSON.stringify(tool.params)}'` : ''}>
					${tool.icon ? `<i class="fa ${tool.icon}"></i>` : ''}
					${this.escapeHtml(tool.name)}
				</button>
			`
		})
		
		html += '</div></div>'
		return html
	}
	
	useTool(event) {
		const toolName = event.currentTarget.dataset.toolName
		const toolParamsStr = event.currentTarget.dataset.toolParams
		let toolParams = {}
		
		if (toolParamsStr) {
			try {
				toolParams = JSON.parse(toolParamsStr)
			} catch (e) {
				console.error('Error parsing tool params:', e)
			}
		}
		
		// Dispatch custom event for tool usage
		const toolEvent = new CustomEvent('attache:tool-used', {
			detail: {
				toolName: toolName,
				toolParams: toolParams
			},
			bubbles: true
		})
		
		document.dispatchEvent(toolEvent)
	}
	
	processMessageContent(content) {
		// Simple implementation - could be extended with markdown processing
		if (!content) return ''
		
		// Replace code blocks - this is a simplistic implementation
		// A real implementation would use a markdown parser
		let processedContent = this.escapeHtml(content)
			.replace(/```(\w+)?\n([\s\S]*?)\n```/g, (match, lang, code) => {
				return `<pre class="code-block${lang ? ' language-' + lang : ''}"><code>${this.escapeHtml(code)}</code></pre>`
			})
			.replace(/`([^`]+)`/g, '<code>$1</code>')
			.replace(/\n/g, '<br>')
		
		return processedContent
	}
	
	initializeCodeBlocks() {
		// If a code highlighting library is available, initialize it here
		if (window.hljs) {
			this.element.querySelectorAll('pre code').forEach((block) => {
				hljs.highlightBlock(block)
			})
		}
	}
	
	scrollToBottom() {
		this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
	}
	
	escapeHtml(text) {
		if (!text) return ''
		
		const div = document.createElement('div')
		div.textContent = text
		return div.innerHTML
	}
}
