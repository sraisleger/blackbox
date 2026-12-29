module Blackbox
	module Work
		module Interfaces
			class MCPResources < Interface


				def add_resource(resource_id, content, metadata = {}, session_id = nil)
				  return false unless active?

				  mcp_session = get_mcp_session(session_id)
				  return false unless mcp_session

				  if @mcp_provider.add_resource(mcp_session, resource_id, content, metadata)
				    publish_event(:resource_added, {
				      resource_id: resource_id,
				      metadata: metadata
				    })
				    true
				  else
				    false
				  end
				end

				def remove_resource(resource_id, session_id = nil)
				  return false unless active?

				  mcp_session = get_mcp_session(session_id)
				  return false unless mcp_session

				  if @mcp_provider.remove_resource(mcp_session, resource_id)
				    publish_event(:resource_removed, {
				      resource_id: resource_id
				    })
				    true
				  else
				    false
				  end
				end

				def add_file_resource(file_path, resource_id = nil, metadata = {}, session_id = nil)
				  return false unless active?
				  return false unless File.exist?(file_path)

				  resource_id ||= File.basename(file_path)
				  content = File.read(file_path)

				  # Auto-detect content type and add to metadata
				  content_type = detect_content_type(file_path)
				  metadata = metadata.merge(content_type: content_type) if content_type

				  add_resource(resource_id, content, metadata, session_id)
				end

				def add_url_resource(url, resource_id = nil, metadata = {}, session_id = nil)
				  return false unless active?

				  require 'open-uri'
				  require 'uri'

				  begin
				    resource_id ||= URI.parse(url).path.split('/').last || "url_resource_#{Time.now.to_i}"
				    content = URI.open(url).read

				    # Auto-detect content type and add to metadata
				    content_type = detect_content_type_from_url(url)
				    metadata = metadata.merge(content_type: content_type, source_url: url) if content_type

				    add_resource(resource_id, content, metadata, session_id)
				  rescue => e
				    publish_event(:resource_error, {
				      error: e.message,
				      url: url
				    })
				    false
				  end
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

				def get_mcp_session(session_id = nil)
				  return session_id if session_id && @mcp_provider.session_exists?(session_id)

				  # Create a new session if one doesn't exist
				  unless @mcp_sessions[@agent.id]
				    new_session = @mcp_provider.create_session(@agent.id)
				    @mcp_sessions[@agent.id] = new_session if new_session
				  end

				  @mcp_sessions[@agent.id]
				end

				def detect_content_type(file_path)
				  ext = File.extname(file_path).downcase

				  case ext
				  when '.txt', '.md' then 'text/plain'
				  when '.html', '.htm' then 'text/html'
				  when '.pdf' then 'application/pdf'
				  when '.json' then 'application/json'
				  when '.csv' then 'text/csv'
				  when '.rb', '.py', '.js', '.ts' then 'text/code'
				  else 'application/octet-stream'
				  end
				end

				def detect_content_type_from_url(url)
				  ext = File.extname(URI.parse(url).path).downcase
				  detect_content_type("file#{ext}")
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
