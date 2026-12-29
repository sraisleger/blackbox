// Attache main JavaScript file
window.Attache = (function() {
	// Private variables
	let _config = {
		domain: 'general',
		context: {},
		sessionId: null
	};
	
	// Initialize the Attache module
	function init(options = {}) {
		// Merge options with defaults
		_config = { ..._config, ...options };
		
		// Register event listeners
		setupEventListeners();
		
		// If session ID is provided, load session data
		if (_config.sessionId) {
			loadSessionData(_config.sessionId);
		}
		
		return _config;
	}
	
	// Initialize for modal interface
	function initModal(options = {}) {
		return init({
			interfaceType: 'modal',
			...options
		});
	}
	
	// Initialize for inline interface
	function initInline(options = {}) {
		return init({
			interfaceType: 'inline',
			...options
		});
	}
	
	// Initialize for sidebar interface
	function initSidebar(options = {}) {
		return init({
			interfaceType: 'sidebar',
			...options
		});
	}
	
	// Initialize for pinned interface
	function initPinned(options = {}) {
		return init({
			interfaceType: 'pinned',
			...options
		});
	}
	
	// Initialize for toggled interface
	function initToggled(options = {}) {
		return init({
			interfaceType: 'toggled',
			...options
		});
	}
	
	// Load session data from server
	function loadSessionData(sessionId) {
		fetch(`/attache/sessions/${sessionId}.json`)
			.then(response => response.json())
			.then(data => {
				// Update config with session data
				_config.sessionData = data;
				
				// Dispatch event with session data
				const event = new CustomEvent('attache:session-loaded', {
					detail: { sessionData: data }
				});
				document.dispatchEvent(event);
			})
			.catch(error => {
				console.error('Error loading session data:', error);
			});
	}
	
	// Set up global event listeners
	function setupEventListeners() {
		// Listen for session updates
		document.addEventListener('attache:session-updated', function(event) {
			const { sessionId, sessionData } = event.detail;
			_config.sessionId = sessionId;
			_config.sessionData = sessionData;
		});
		
		// Listen for tool execution responses
		document.addEventListener('attache:tool-executed', function(event) {
			const { toolName, result } = event.detail;
			
			// Dispatch message event with tool result
			const messageEvent = new CustomEvent('attache:message-received', {
				detail: {
					message: {
						content: `Tool "${toolName}" executed with result: ${JSON.stringify(result)}`,
						tools: []
					},
					isTyping: false
				}
			});
			document.dispatchEvent(messageEvent);
		});
		
		// Listen for stream events
		const eventSource = new EventSource('/attache/stream');
		
		eventSource.addEventListener('message', function(event) {
			const data = JSON.parse(event.data);
			
			if (data.type === 'typing') {
				// Dispatch typing indicator event
				const typingEvent = new CustomEvent('attache:message-received', {
					detail: {
						message: data.content,
						isTyping: true
					}
				});
				document.dispatchEvent(typingEvent);
			} else if (data.type === 'message') {
				// Dispatch complete message event
				const messageEvent = new CustomEvent('attache:message-received', {
					detail: {
						message: data.message,
						isTyping: false
					}
				});
				document.dispatchEvent(messageEvent);
			} else if (data.type === 'tool') {
				// Dispatch tool execution event
				const toolEvent = new CustomEvent('attache:tool-executed', {
					detail: {
						toolName: data.toolName,
						result: data.result
					}
				});
				document.dispatchEvent(toolEvent);
			} else if (data.type === 'error') {
				// Dispatch error event
				const errorEvent = new CustomEvent('attache:error', {
					detail: {
						error: data.error
					}
				});
				document.dispatchEvent(errorEvent);
			}
		});
		
		eventSource.addEventListener('error', function() {
			console.error('EventSource error');
			// Reconnect after a delay
			setTimeout(() => {
				eventSource.close();
				setupEventListeners();
			}, 5000);
		});
	}
	
	// Execute a tool
	function executeTool(toolName, params = {}) {
		const data = {
			tool_name: toolName,
			tool_params: params,
			session_id: _config.sessionId,
			path: window.location.pathname,
			domain: _config.domain
		};
		
		return fetch('/attache/tool', {
			method: 'POST',
			headers: {
				'Content-Type': 'application/json',
				'X-Requested-With': 'XMLHttpRequest'
			},
			body: JSON.stringify(data)
		})
		.then(response => response.json())
		.then(result => {
			// Dispatch tool executed event
			const event = new CustomEvent('attache:tool-executed', {
				detail: {
					toolName: toolName,
					result: result
				}
			});
			document.dispatchEvent(event);
			
			return result;
		});
	}
	
	// Send a message
	function sendMessage(message, context = {}) {
		const data = {
			message: message,
			session_id: _config.sessionId,
			path: window.location.pathname,
			domain: _config.domain,
			context: { ..._config.context, ...context }
		};
		
		return fetch('/attache/messages', {
			method: 'POST',
			headers: {
				'Content-Type': 'application/json',
				'X-Requested-With': 'XMLHttpRequest'
			},
			body: JSON.stringify(data)
		})
		.then(response => response.json());
	}
	
	// Public API
	return {
		init,
		initModal,
		initInline,
		initSidebar,
		initPinned,
		initToggled,
		executeTool,
		sendMessage,
		getConfig: function() {
			return { ..._config };
		}
	};
})();

// Initialize Attache when document is ready
document.addEventListener('DOMContentLoaded', function() {
	// Check if there's an auto-init element
	const autoInitEl = document.querySelector('[data-attache-auto-init]');
	
	if (autoInitEl) {
		const options = {
			domain: autoInitEl.dataset.attacheDomain || 'general',
			interfaceType: autoInitEl.dataset.attacheInterfaceType || 'modal',
			context: JSON.parse(autoInitEl.dataset.attacheContext || '{}'),
			sessionId: autoInitEl.dataset.attacheSessionId || null
		};
		
		window.Attache.init(options);
	}
});

// Export to Rails UJS for easier integration
if (typeof window.Rails !== 'undefined') {
	window.Rails.Attache = window.Attache;
}
