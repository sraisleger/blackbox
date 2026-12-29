# Session Loop - Orchestrates conversation turns with event publishing

module Blackbox
	module Session
		class SessionLoop
			attr_reader :session, :processor

			def initialize(session:, processor:)
				@session = session
				@processor = processor
				@running = false
			end

			# Run a single conversation turn
			def turn(user_input)
				# Add user message
				user_message = @session.add_message(
					role: 'user',
					content: user_input
				)

				EventBus.publish('session.turn_started', {
					session_id: @session.id,
					message_id: user_message.id
				})

				start_time = Time.now

				begin
					# Process with LLM
					messages = @session.messages_for_llm
					response = @processor.process(messages)

					# Add assistant response
					assistant_message = @session.add_message(
						role: response[:role],
						content: response[:content],
						finish_reason: response[:finish_reason]
					)

					EventBus.publish('session.turn_completed', {
						session_id: @session.id,
						user_message_id: user_message.id,
						assistant_message_id: assistant_message.id,
						duration: Time.now - start_time
					})

					assistant_message

				rescue => e
					EventBus.publish('session.turn_failed', {
						session_id: @session.id,
						error: e.message,
						duration: Time.now - start_time
					})

					raise
				end
			end

			# Run conversation loop with streaming
			def run_streaming(user_input, &block)
				# Add user message
				user_message = @session.add_message(
					role: 'user',
					content: user_input
				)

				EventBus.publish('session.turn_started', {
					session_id: @session.id,
					message_id: user_message.id,
					streaming: true
				})

				# Create streaming message
				streamer = @session.stream_message(role: 'assistant') do |part|
					block.call(part) if block
				end

				start_time = Time.now

				begin
					# Stream from LLM
					messages = @session.messages_for_llm
					@processor.provider.stream(messages: messages, tools: @processor.tools) do |chunk|
						if chunk[:content]
							streamer << chunk[:content]
						end
					end

					# Finalize streaming
					assistant_message = streamer.finalize!

					EventBus.publish('session.turn_completed', {
						session_id: @session.id,
						user_message_id: user_message.id,
						assistant_message_id: assistant_message.id,
						duration: Time.now - start_time,
						streaming: true
					})

					assistant_message

				rescue => e
					EventBus.publish('session.turn_failed', {
						session_id: @session.id,
						error: e.message,
						duration: Time.now - start_time
					})

					raise
				end
			end

			# Run multi-turn conversation with tool support
			def run_with_tools(user_input, max_turns: 10)
				turn_count = 0

				# Add initial user message
				@session.add_message(role: 'user', content: user_input)

				EventBus.publish('session.multi_turn_started', {
					session_id: @session.id,
					max_turns: max_turns
				})

				start_time = Time.now

				begin
					while turn_count < max_turns
						turn_count += 1

						# Process with tools
						messages = @session.messages_for_llm
						response = @processor.process(messages)

						# Add assistant response
						@session.add_message(
							role: response[:role],
							content: response[:content],
							tool_calls: response[:tool_calls]
						)

						# If no tool calls, we're done
						break if response[:tool_calls].empty?

						# Execute tools and add results
						response[:tool_calls].each do |tool_call|
							result = execute_tool(tool_call)
							@session.add_message(
								role: 'tool',
								content: result[:content],
								tool_call_id: tool_call[:id]
							)
						end
					end

					EventBus.publish('session.multi_turn_completed', {
						session_id: @session.id,
						turns: turn_count,
						duration: Time.now - start_time
					})

					@session.messages.last

				rescue => e
					EventBus.publish('session.multi_turn_failed', {
						session_id: @session.id,
						turns: turn_count,
						error: e.message,
						duration: Time.now - start_time
					})

					raise
				end
			end

			private

			def execute_tool(tool_call)
				Tool::Registry.execute(
					tool_call[:name],
					tool_call[:args],
					workspace: @session.workspace
				)
			end
		end
	end
end
