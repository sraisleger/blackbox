module Blackbox
	module Work
		module Interfaces
			class MCPPrompts < Interface


				def initialize(agent:, workspace:, **config)
				  super
				  @prompts = {}
				  load_prompts
				end

				def get_prompt(prompt_id, variables = {})
				  return nil unless active?
				  return nil unless @prompts[prompt_id.to_sym]

				  prompt = @prompts[prompt_id.to_sym]
				  interpolate_prompt(prompt, variables)
				end

				def send_prompt(prompt_id, variables = {}, opts = {})
				  return nil unless active?

				  prompt_text = get_prompt(prompt_id, variables)
				  return nil unless prompt_text

				  mcp_session = get_mcp_session(opts[:session_id])
				  return nil unless mcp_session

				  response = @mcp_provider.send_message(
				    mcp_session,
				    prompt_text,
				    opts.slice(:model, :temperature, :max_tokens, :context)
				  )

				  publish_event(:prompt_sent, {
				    prompt_id: prompt_id,
				    variables: variables,
				    response_id: response.id
				  })

				  response
				end

				def add_prompt(prompt_id, prompt_text, metadata = {})
				  return false unless active?

				  @prompts[prompt_id.to_sym] = {
				    text: prompt_text,
				    metadata: metadata
				  }

				  publish_event(:prompt_added, {
				    prompt_id: prompt_id,
				    metadata: metadata
				  })

				  true
				end

				def remove_prompt(prompt_id)
				  return false unless active?
				  return false unless @prompts[prompt_id.to_sym]

				  @prompts.delete(prompt_id.to_sym)

				  publish_event(:prompt_removed, {
				    prompt_id: prompt_id
				  })

				  true
				end

				protected

				def setup
				  @mcp_provider = @workspace.service(:mcp_provider)
				  @mcp_sessions = {}
				end

				def cleanup
				  @mcp_sessions.each_value do |session_id|
				    @mcp_provider.close_session(session_id)
				  end
				  @mcp_sessions.clear
				end

				private

				def load_prompts
				  # Load prompts from configuration or database
				  prompt_file = @config[:prompts_file] || "config/mcp_prompts.yml"
				  return unless File.exist?(prompt_file)

				  require 'yaml'
				  prompts_data = YAML.load_file(prompt_file)

				  prompts_data.each do |id, data|
				    @prompts[id.to_sym] = {
				      text: data['text'],
				      metadata: data['metadata'] || {}
				    }
				  end
				end

				def interpolate_prompt(prompt, variables)
				  result = prompt[:text].dup

				  variables.each do |key, value|
				    result.gsub!("{{#{key}}}", value.to_s)
				  end

				  result
				end

				def get_mcp_session(session_id = nil)
				  return session_id if session_id && @mcp_provider.session_exists?(session_id)

				  # Create a new session if one doesn't exist
				  unless @mcp_sessions[@agent.id]
				    new_session = @mcp_provider.create_session(@agent.id)
				    @mcp_sessions[@agent.id] = new_session if new_session
				  end

				  @mcp_sessions[@agent.id]
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
