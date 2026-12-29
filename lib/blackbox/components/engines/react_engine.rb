module Blackbox
	module Components
		module Engines
			class ReactEngine < BaseEngine

				def initialize(context: {}, options: {})
					super
					@max_iterations = options[:max_iterations] || 5
					@tools = options[:tools] || []
				end

				# Process input using a React (Thought, Action, Observation) loop
				def process(input, context: {})
					merged_context = @context.merge(context)

					# Initialize state
					state = {
						input: input,
						thoughts: [],
						actions: [],
						observations: [],
						iteration: 0,
						complete: false,
						final_answer: nil
					}

					# Run the React loop
					while !state[:complete] && state[:iteration] < @max_iterations
						state = step(state, merged_context)
					end

					# Return the final answer or a summary of the process
					state[:final_answer] || summarize_process(state)
				end

				# Execute a single step of the React loop
				def step(state, context)
					# Increment iteration counter
					state[:iteration] += 1

					# Generate thought
					thought = generate_thought(state, context)
					state[:thoughts] << thought

					# Check if the process is complete
					if thought[:type] == :final_answer
						state[:complete] = true
						state[:final_answer] = thought[:content]
						return state
					end

					# Generate action
					action = generate_action(thought, state, context)
					state[:actions] << action

					# Execute action and get observation
					observation = execute_action(action, state, context)
					state[:observations] << observation

					state
				end

				# Check if this engine supports streaming
				def supports_streaming?
					true
				end

				# Stream the React process step by step
				def stream(input, context: {}, &block)
					merged_context = @context.merge(context)

					# Initialize state
					state = {
						input: input,
						thoughts: [],
						actions: [],
						observations: [],
						iteration: 0,
						complete: false,
						final_answer: nil
					}

					# Run the React loop
					while !state[:complete] && state[:iteration] < @max_iterations
						previous_state = state.deep_dup
						state = step(state, merged_context)

						# Yield the changes to the block
						yield diff_states(previous_state, state) if block_given?
					end

					# Return the final answer or a summary of the process
					state[:final_answer] || summarize_process(state)
				end

				private

				# Generate a thought based on the current state
				def generate_thought(state, context)
					# Format the prompt for the LLM
					prompt = format_thought_prompt(state, context)

					# Get a response from the LLM
					response = context[:provider].complete(prompt)

					# Parse the thought from the response
					parse_thought(response)
				end

				# Generate an action based on the thought
				def generate_action(thought, state, context)
					# If the thought indicates a final answer, return a special action
					if thought[:type] == :final_answer
						return { type: :final_answer, name: "Final Answer", params: { answer: thought[:content] } }
					end

					# Format the prompt for the LLM
					prompt = format_action_prompt(thought, state, context)

					# Get a response from the LLM
					response = context[:provider].complete(prompt)

					# Parse the action from the response
					parse_action(response)
				end

				# Execute an action and get the observation
				def execute_action(action, state, context)
					# If the action is a final answer, return a special observation
					if action[:type] == :final_answer
						return { type: :final_answer, content: action[:params][:answer] }
					end

					# Find the tool by name
					tool = @tools.find { |t| t.name == action[:name] }

					if tool
						begin
							# Execute the tool with the parameters
							result = tool.execute(**action[:params])
							{ type: :tool_result, content: result, tool: action[:name] }
						rescue => e
							# If there's an error, return an error observation
							{ type: :error, content: "Error executing tool #{action[:name]}: #{e.message}", tool: action[:name] }
						end
					else
						# If the tool is not found, return an error observation
						{ type: :error, content: "Tool not found: #{action[:name]}", tool: action[:name] }
					end
				end

				# Format the prompt for generating a thought
				def format_thought_prompt(state, context)
					# Build the prompt based on the state and context
					# This would be customized based on the specific implementation
					[]
				end

				# Format the prompt for generating an action
				def format_action_prompt(thought, state, context)
					# Build the prompt based on the thought, state, and context
					# This would be customized based on the specific implementation
					[]
				end

				# Parse a thought from a response
				def parse_thought(response)
					# Parse the response to extract the thought
					# This would be customized based on the specific implementation
					{ type: :thought, content: response }
				end

				# Parse an action from a response
				def parse_action(response)
					# Parse the response to extract the action
					# This would be customized based on the specific implementation
					{ type: :action, name: "Unknown", params: {} }
				end

				# Generate a summary of the process
				def summarize_process(state)
					# Generate a summary of the React process
					# This would be customized based on the specific implementation
					"Process completed after #{state[:iteration]} iterations."
				end

				# Calculate the difference between two states (for streaming)
				def diff_states(old_state, new_state)
					diff = {}

					# Check for new thoughts
					if old_state[:thoughts].size < new_state[:thoughts].size
						diff[:thought] = new_state[:thoughts].last
					end

					# Check for new actions
					if old_state[:actions].size < new_state[:actions].size
						diff[:action] = new_state[:actions].last
					end

					# Check for new observations
					if old_state[:observations].size < new_state[:observations].size
						diff[:observation] = new_state[:observations].last
					end

					# Check for completion
					if !old_state[:complete] && new_state[:complete]
						diff[:complete] = true
						diff[:final_answer] = new_state[:final_answer]
					end

					diff
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
