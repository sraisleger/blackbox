module Blackbox
	module Components
		module Providers
			class Mcp

				attr_reader :config, :client

				def initialize(config)
				  @config = config
				  @client = setup_client
				  @sessions = {}
				end

				def create_session(agent_id, context = {})
				  session_id = SecureRandom.uuid
				  @sessions[session_id] = {
				    agent_id: agent_id,
				    context: context,
				    resources: {},
				    tools: [],
				    created_at: Time.now
				  }
				  session_id
				end

				def close_session(session_id)
				  return false unless @sessions[session_id]
				  @sessions.delete(session_id)
				  true
				end

				def send_message(session_id, message, opts = {})
				  return nil unless @sessions[session_id]

				  session = @sessions[session_id]
				  context = build_context(session, opts[:context] || {})

				  response = @client.messages.create(
				    model: opts[:model] || config[:default_model],
				    messages: [
				      { role: "user", content: message }
				    ],
				    context: context,
				    temperature: opts[:temperature] || config[:default_temperature] || 0.7,
				    max_tokens: opts[:max_tokens] || config[:default_max_tokens] || 1024
				  )

				  store_response_artifacts(session_id, response)
				  response
				end

				def add_resource(session_id, resource_id, content, metadata = {})
				  return false unless @sessions[session_id]

				  @sessions[session_id][:resources][resource_id] = {
				    content: content,
				    metadata: metadata,
				    added_at: Time.now
				  }
				  true
				end

				def remove_resource(session_id, resource_id)
				  return false unless @sessions[session_id]
				  return false unless @sessions[session_id][:resources][resource_id]

				  @sessions[session_id][:resources].delete(resource_id)
				  true
				end

				def register_tool(session_id, tool_config)
				  return false unless @sessions[session_id]

				  @sessions[session_id][:tools] << tool_config
				  true
				end

				def unregister_tool(session_id, tool_name)
				  return false unless @sessions[session_id]

				  @sessions[session_id][:tools].reject! { |t| t[:name] == tool_name }
				  true
				end

				private

				def setup_client
				  require 'anthropic'

				  Anthropic::Client.new(
				    api_key: config[:api_key],
				    base_url: config[:base_url] || "https://api.anthropic.com",
				    timeout: config[:timeout] || 120
				  )
				end

				def build_context(session, additional_context)
				  context = {
				    conversation_id: session[:agent_id],
				    documents: session[:resources].map do |id, resource|
				      {
				        id: id,
				        text: resource[:content],
				        metadata: resource[:metadata]
				      }
				    end
				  }

				  if session[:tools].any?
				    context[:tools] = session[:tools]
				  end

				  context.merge(additional_context)
				end

				def store_response_artifacts(session_id, response)
				  # Store any artifacts from the response for later use
				  # This could include tool outputs, citations, etc. 
				  # Artifact < Obj 
				  # session_id: uuid
				  # content: :text,
				  # summary: :text,
				  # description: :string
				  # data: jsonb
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
