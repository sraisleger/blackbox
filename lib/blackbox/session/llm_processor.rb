# LLM Session Processor - Processes messages through LLM with tool support

require 'leashed'

module Blackbox
	module Session
		class LLMProcessor
			attr_reader :provider, :workspace, :tools

			def initialize(provider:, workspace:, tools: [])
				@provider = provider
				@workspace = workspace
				@tools = tools || []
			end

			# Process a conversation turn with LLM
			# Returns the assistant's response message
			def process(messages)
				# Publish start event
				EventBus.publish('llm.processing_started', {
					message_count: messages.size,
					workspace: workspace.box_name
				})

				start_time = Time.now
				response_parts = []
				tool_calls = []

				begin
					# Stream LLM response
					provider.stream(messages: messages, tools: available_tools) do |chunk|
						case chunk[:type]
						when :text
							response_parts << chunk[:content] if chunk[:content]
							
							EventBus.publish('llm.chunk_received', {
								type: 'text',
								content: chunk[:content]
							})

						when :tool_call
							# Extract tool call information
							tool_call = extract_tool_call(chunk)
							tool_calls << tool_call if tool_call

							EventBus.publish('llm.tool_call_requested', {
								tool: tool_call[:name],
								args: tool_call[:args]
							})

							# Execute tool
							tool_result = execute_tool(tool_call)
							response_parts << format_tool_result(tool_result)
						end
					end

					response = {
						role: 'assistant',
						content: response_parts.join(''),
						tool_calls: tool_calls,
						finish_reason: 'stop'
					}

					EventBus.publish('llm.processing_completed', {
						duration: Time.now - start_time,
						content_length: response[:content].length,
						tool_calls_count: tool_calls.size
					})

					# Leashed audit + cost tracking
					if defined?(::Leashed) && Leashed.booted?
						Leashed.audit.emit("llm.processing_completed", {
							duration: Time.now - start_time,
							content_length: response[:content].length
						})
						if @provider.respond_to?(:model)
							Leashed.config.cost_tracker.add_usage(
								model: @provider.model,
								input_tokens: 0,
								output_tokens: response[:content].length / 4
							)
						end
					end

					response

				rescue => e
					EventBus.publish('llm.processing_failed', {
						error: e.message,
						duration: Time.now - start_time
					})

					raise Blackbox::LLMError, "LLM processing failed: #{e.message}"
				end
			end

			# Process with tool execution loop
			# Continues until no more tool calls
			def process_with_tools(messages, max_iterations: 10)
				iteration = 0
				current_messages = messages.dup

				while iteration < max_iterations
					iteration += 1

					response = process(current_messages)

					# Add assistant response to messages
					current_messages << response

					# If no tool calls, we're done
					break if response[:tool_calls].empty?

					# Add tool results to messages
					response[:tool_calls].each do |tool_call|
						tool_result = execute_tool(tool_call)
						current_messages << {
							role: 'tool',
							tool_call_id: tool_call[:id],
							content: tool_result[:content]
						}
					end
				end

				if iteration >= max_iterations
					EventBus.publish('llm.max_iterations_reached', {
						iterations: iteration
					})
				end

				current_messages
			end

			private

			def available_tools
				# Get tools allowed in this workspace
				Tool::Registry.resolve(workspace)
			end

			def extract_tool_call(chunk)
				# Extract tool call from chunk
				# Format depends on provider response
				{
					id: SecureRandom.uuid,
					name: chunk[:tool_name] || chunk[:name],
					args: chunk[:arguments] || chunk[:args] || {}
				}
			rescue => e
				EventBus.publish('llm.tool_extraction_failed', {
					error: e.message,
					chunk: chunk
				})
				nil
			end

			def execute_tool(tool_call)
				tool_name = tool_call[:name]
				tool_args = tool_call[:args]

				# Set workspace in thread local for tools to access
				Thread.current[:blackbox_workspace] = workspace

				begin
					result = Tool::Registry.execute(
						tool_name,
						tool_args,
						workspace: workspace
					)

					{
						success: true,
						tool: tool_name,
						content: result.to_json
					}
				rescue => e
					{
						success: false,
						tool: tool_name,
						error: e.message,
						content: "Error executing #{tool_name}: #{e.message}"
					}
				ensure
					Thread.current[:blackbox_workspace] = nil
				end
			end

			def format_tool_result(result)
				if result[:success]
					"\n[Tool: #{result[:tool]}]\n#{result[:content]}\n"
				else
					"\n[Tool Error: #{result[:tool]}]\n#{result[:error]}\n"
				end
			end
		end
	end
end
