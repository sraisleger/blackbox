import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "dialog", "input", "messages", "sendButton", "closeButton", "toolsContainer" ]
  static values = { 
    currentPath: String,
    domain: { type: String, default: "general" },
    context: Object
  }

  initialize() {
    // Make sure dialog is closed before controller connects
    const dialogElement = document.querySelector('.attache-dialog')
    if (dialogElement && dialogElement.open) {
      dialogElement.close()
    }
  }

  connect() {
    // Force close the dialog as soon as controller connects
    if (this.hasDialogTarget && this.dialogTarget.open) {
      // Force close immediately
      this.dialogTarget.close()
    }
    
    // Add event listener for ESC key to close dialog
    if (this.hasDialogTarget) {
      this.dialogTarget.addEventListener('cancel', this.close.bind(this))
    }
    
    // Initialize conversation
    this.resetConversation()
    
    // Load tools after a short delay to ensure the dialog is fully closed first
    setTimeout(() => {
      this.loadToolsForCurrentRoute()
    }, 100)
    
    // Set up Turbo event handling
    document.addEventListener('turbo:load', () => {
      // Ensure dialog is closed after Turbo loads a new page
      if (this.hasDialogTarget && this.dialogTarget.open) {
        this.dialogTarget.close()
      }
    })
  }

  open() {
    if (this.hasDialogTarget) {
      // Make sure dialog is ready to be displayed
      this.dialogTarget.removeAttribute('inert');
      this.dialogTarget.removeAttribute('hidden');
      
      // Use setTimeout to ensure DOM updates before showing modal
      setTimeout(() => {
        // Show the modal
        this.dialogTarget.showModal();
        
        // Focus the input field
        if (this.hasInputTarget) {
          this.inputTarget.focus();
        }
      }, 10);
    }
  }

  close() {
    // Ensure dialog is properly closed
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close();
      
      // Add inert and hidden attributes after closing
      // This provides additional protection against the dialog showing unexpectedly
      setTimeout(() => {
        this.dialogTarget.setAttribute('inert', '');
        this.dialogTarget.setAttribute('hidden', '');
      }, 10);
    }
  }

  loadToolsForCurrentRoute() {
    if (!this.hasToolsContainerTarget) return
    
    const currentPath = this.currentPathValue || window.location.pathname
    const domain = this.domainValue 
    let contextParam = ''
    
    if (this.hasContextValue) {
      contextParam = `&context=${encodeURIComponent(JSON.stringify(this.contextValue))}`
    }
    
    fetch(`/attache/tools?path=${encodeURIComponent(currentPath)}&domain=${encodeURIComponent(domain)}${contextParam}`, {
      headers: {
        'Accept': 'application/json, text/vnd.turbo-stream.html',
        'X-Requested-With': 'XMLHttpRequest',
        'Turbo-Frame': 'attache_tools'
      }
    })
    .then(response => {
      // Check if response is ok before trying to parse
      if (!response.ok) {
        if (response.status === 401) {
          throw new Error('Authentication required');
        }
        throw new Error(`Server responded with ${response.status}`);
      }
      
      const contentType = response.headers.get('Content-Type') || ''
      if (contentType.includes('text/vnd.turbo-stream.html')) {
        return response.text().then(html => ({ isStream: true, html }))
      }
      return response.json().then(data => ({ isStream: false, data }))
    })
    .then(result => {
      if (result.isStream) {
        // Let Turbo handle the response
        const template = document.createElement('template')
        template.innerHTML = result.html
        Turbo.renderStreamMessage(template.content)
      } else {
        // Handle JSON response manually
        if (this.hasToolsContainerTarget) {
          this.toolsContainerTarget.innerHTML = result.data.toolsHtml
        }
      }
    })
    .catch(error => {
      console.error("Error loading tools:", error)
      // Handle authentication errors gracefully
      if (error.message === 'Authentication required' && this.hasMessagesTarget) {
        this.messagesTarget.innerHTML = `
          <div class="attache-message system-message">
            <div class="message-content">
              Please <a href="/login">sign in</a> to use the assistant.
            </div>
          </div>
        `;
      }
    })
  }

  resetConversation() {
    if (!this.hasMessagesTarget) return
    
    // The greeting is now handled in the HTML template
    // This method is kept for compatibility and can be extended
    // as needed by applications
  }

  selectCommonQuestion(event) {
    event.preventDefault()
    const question = event.currentTarget.dataset.question
    if (this.hasInputTarget) {
      this.inputTarget.value = question
      this.sendMessage()
    }
  }
  
  activateTool(event) {
    event.preventDefault()
    const toolId = event.currentTarget.dataset.tool
    const toolParam = event.currentTarget.dataset.appAssistToolParam
    
    if (this.hasInputTarget) {
      let message = `Use the ${toolId} tool`
      if (toolParam) {
        message += ` with ${toolParam}`
      }
      this.inputTarget.value = message
      this.sendMessage()
    }
  }

  sendMessage(event) {
    if (event) event.preventDefault()
    
    if (!this.hasInputTarget || !this.hasMessagesTarget) return
    
    const message = this.inputTarget.value.trim()
    if (!message) return

    // Add user message to the chat
    this.appendMessage('user', message)
    
    // Clear input
    this.inputTarget.value = ''
    
    // Disable send button while processing
    if (this.hasSendButtonTarget) {
      this.sendButtonTarget.disabled = true
    }
    
    // Get any tool-specific data
    const toolData = this.getToolData()
    
    // Prepare the request data
    const requestData = {
      message: message,
      path: this.currentPathValue || window.location.pathname,
      domain: this.domainValue,
      tools: toolData
    }
    
    // Add context if available
    if (this.hasContextValue) {
      requestData.context = this.contextValue
    }
    
    // Send to server with Turbo Stream support
    fetch('/attache/messages', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json, text/vnd.turbo-stream.html',
        'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]')?.content || '',
        'X-Requested-With': 'XMLHttpRequest',
        'Turbo-Frame': 'attache_messages'
      },
      body: JSON.stringify(requestData)
    })
    .then(response => {
      if (!response.ok) {
        throw new Error(`Server responded with ${response.status}`)
      }
      const contentType = response.headers.get('Content-Type') || ''
      if (contentType.includes('text/vnd.turbo-stream.html')) {
        return response.text().then(html => ({ isStream: true, html }))
      }
      return response.json().then(data => ({ isStream: false, data }))
    })
    .then(result => {
      if (result.isStream) {
        // Let Turbo handle the response
        const template = document.createElement('template')
        template.innerHTML = result.html
        Turbo.renderStreamMessage(template.content)
      } else {
        // Handle JSON response manually
        this.appendMessage('assistant', result.data.response)
        
        // Update tools if provided
        if (result.data.toolsHtml && this.hasToolsContainerTarget) {
          this.toolsContainerTarget.innerHTML = result.data.toolsHtml
        }
      }
      
      // Re-enable send button
      if (this.hasSendButtonTarget) {
        this.sendButtonTarget.disabled = false
      }
    })
    .catch(error => {
      console.error('Error:', error)
      this.appendMessage('system', 'Sorry, there was an error processing your request.')
      if (this.hasSendButtonTarget) {
        this.sendButtonTarget.disabled = false
      }
    })
  }

  appendMessage(sender, content) {
    if (!this.hasMessagesTarget) return
    
    // Check if the greeting is still there and remove it
    const greeting = this.messagesTarget.querySelector('.attache-greeting')
    if (greeting) {
      greeting.remove()
    }
    
    const messageElement = document.createElement('div')
    messageElement.className = `attache-message ${sender}-message`
    messageElement.id = `message_${Date.now()}`
    messageElement.innerHTML = `
      <div class="message-content">
        ${this.formatMessage(content)}
      </div>
    `
    this.messagesTarget.appendChild(messageElement)
    
    // Scroll to the bottom of messages
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }

  formatMessage(content) {
    // Convert line breaks to HTML breaks
    return content
      .replace(/\n/g, '<br>')
      .replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>') // Bold
      .replace(/\*(.*?)\*/g, '<em>$1</em>') // Italic
  }

  getToolData() {
    // Collect any tool-specific data from the UI
    const toolData = {}
    
    // Look for active tools in the tools container
    if (this.hasToolsContainerTarget) {
      const activeTools = this.toolsContainerTarget.querySelectorAll('.tool-item.active')
      activeTools.forEach(tool => {
        const toolId = tool.dataset.toolId
        const toolInput = tool.querySelector('input, select, textarea')
        if (toolId && toolInput) {
          toolData[toolId] = toolInput.value
        }
      })
    }
    
    return toolData
  }

  handleKeydown(event) {
    // Submit on enter (without shift)
    if (event.key === 'Enter' && !event.shiftKey && event.target === this.inputTarget) {
      event.preventDefault()
      this.sendMessage()
    }
  }
}
