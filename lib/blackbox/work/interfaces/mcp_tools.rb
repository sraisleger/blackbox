module Blackbox
	module Work
		module Interfaces
			class MCPTools < Interface


				def register_tool(tool_config, session_id = nil)
				  return false unless active?
				  return false unless valid_tool_config?(tool_config)

				  mcp_session = get_mcp_session(session_id)
				  return false unless mcp_session

				  if @mcp_provider.register_tool(mcp_session, tool_config)
				    publish_event(:tool_registered, {
				      tool_name: tool_config[:name],
				      tool_description: tool_config[:description]
				    })
				    true
				  else
				    false
				  end
				end

				def unregister_tool(tool_name, session_id = nil)
				  return false unless active?

				  mcp_session = get_mcp_session(session_id)
				  return false unless mcp_session

				  if @mcp_provider.unregister_tool(mcp_session, tool_name)
				    publish_event(:tool_unregistered, {
				      tool_name: tool_name
				    })
				    true
				  else
				    false
				  end
				end

				def register_tool_from_file(file_path, session_id = nil)
				  return false unless active?
				  return false unless File.exist?(file_path)

				  require 'yaml'
				  begin
				    tool_config = YAML.load_file(file_path)
				    register_tool(tool_config, session_id)
				  rescue => e
				    publish_event(:tool_error, {
				      error: e.message,
				      file_path: file_path
				    })
				    false
				  end
				end

				def register_standard_tools(session_id = nil)
				  return false unless active?

				  tools_dir = @config[:tools_dir] || "config/mcp_tools"
				  return false unless Dir.exist?(tools_dir)

				  success = true
				  Dir.glob("#{tools_dir}/*.yml").each do |tool_file|
				    success = register_tool_from_file(tool_file, session_id) && success
				  end

				  success
				end

				def handle_tool_call(tool_call, session_id = nil)
				  return nil unless active?

				  tool_name = tool_call[:name]
				  tool_params = tool_call[:parameters]

				  handler = find_tool_handler(tool_name)
				  return nil unless handler

				  begin
				    result = if handler.is_a?(Proc)
				      handler.call(tool_params)
				    elsif handler.is_a?(Symbol) && @agent.respond_to?(handler)
				      @agent.send(handler, tool_params)
				    else
				      execute_external_handler(handler, tool_params)
				    end

				    publish_event(:tool_called, {
				      tool_name: tool_name,
				      parameters: tool_params,
				      success: true
				    })

				    result
				  rescue => e
				    publish_event(:tool_error, {
				      tool_name: tool_name,
				      error: e.message
				    })
				    { error: e.message }
				  end
				end

				def register_tool_handler(tool_name, handler)
				  @tool_handlers[tool_name.to_sym] = handler
				end

				protected

				def setup
				  @mcp_provider = @workspace.service(:mcp_provider)
				  @mcp_sessions = {}
				  @tool_handlers = {}
				  load_tool_handlers
				end

				def cleanup
				  @mcp_sessions.each_value do |session_id|
				    @mcp_provider.close_session(session_id)
				  end
				  @mcp_sessions.clear
				  @tool_handlers.clear
				end

				private

				def get_mcp_session(session_id = nil)
				  return session_id if session_id && @mcp_provider.session_exists?(session_id)

				  # Create a new session if one doesn't exist
				  unless @mcp_sessions[@agent.id]
				    new_session = @mcp_provider.create_session(@agent.id)
				    @mcp_sessions[@agent.id] = new_session if new_session
				  end

				  @mcp_sessions[@agent.id]
				end

				def valid_tool_config?(config)
				  return false unless config.is_a?(Hash)
				  return false unless config[:name].is_a?(String) && !config[:name].empty?
				  return false unless config[:description].is_a?(String) && !config[:description].empty?

				  # Parameters should be a Schema object or Hash
				  if config[:parameters]
				    return false unless config[:parameters].is_a?(Hash)
				  end

				  true
				end

				def find_tool_handler(tool_name)
				  @tool_handlers[tool_name.to_sym]
				end

				def execute_external_handler(handler, params)
				  if handler.is_a?(String) && handler.start_with?('http')
				    execute_http_handler(handler, params)
				  elsif handler.is_a?(String)
				    execute_command_handler(handler, params)
				  else
				    { error: "Unknown handler type" }
				  end
				end

				def execute_http_handler(url, params)
				  require 'net/http'
				  require 'uri'
				  require 'json'

				  uri = URI(url)
				  http = Net::HTTP.new(uri.host, uri.port)
				  http.use_ssl = (uri.scheme == "https")

				  request = Net::HTTP::Post.new(uri.path)
				  request["Content-Type"] = "application/json"
				  request.body = params.to_json

				  response = http.request(request)
				  JSON.parse(response.body, symbolize_names: true)
				rescue => e
				  { error: e.message }
				end

				def execute_command_handler(command, params)
				  require 'json'
				  require 'open3'

				  # Write params to temporary file to avoid command injection
				  params_file = Tempfile.new(['tool_params', '.json'])
				  params_file.write(params.to_json)
				  params_file.close

				  command_with_args = "#{command} #{params_file.path}"
				  stdout, stderr, status = Open3.capture3(command_with_args)

				  params_file.unlink

				  if status.success?
				    begin
				      JSON.parse(stdout, symbolize_names: true)
				    rescue
				      { result: stdout }
				    end
				  else
				    { error: stderr }
				  end
				end

				def load_tool_handlers
				  # Load tool handlers from configuration
				  return unless @config[:handlers_file]
				  return unless File.exist?(@config[:handlers_file])

				  require 'yaml'
				  handlers_config = YAML.load_file(@config[:handlers_file])

				  handlers_config.each do |tool_name, handler_config|
				    if handler_config.is_a?(String)
				      @tool_handlers[tool_name.to_sym] = handler_config
				    elsif handler_config.is_a?(Hash) && handler_config['method']
				      method_name = handler_config['method'].to_sym
				      @tool_handlers[tool_name.to_sym] = method_name
				    end
				  end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
