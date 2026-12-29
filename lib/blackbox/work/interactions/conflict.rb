module Blackbox
	module Work
		module Interactions
			class Conflict < Base

				attr_reader :topic, :positions, :arguments, :evidence, :evaluation_criteria

				DEFAULT_CRITERIA = {
					logical_consistency: 0.25,
					evidence_quality: 0.25,
					relevance: 0.25,
					persuasiveness: 0.25
				}.freeze

				def self.desc
					"A Conflict Interaction structures adversarial or competitive exchanges, such as " \
					"debates or negotiation scenarios. It provides a formal framework for agents to " \
					"present claims, counter-claims, and evidence, with a mechanism for evaluating " \
					"the strength of arguments and determining a winner or resolution."
				end

				def initialize(workspace: nil, supervisor: nil, topic: nil, positions: [], evaluation_criteria: {}, **options)
					super(workspace: workspace, supervisor: supervisor, **options.slice(:context))

					@topic = topic
					@positions = {}
					@arguments = {}
					@evidence = {}
					@evaluation_criteria = evaluation_criteria.any? ? evaluation_criteria : DEFAULT_CRITERIA.dup
					@current_round = 0
					@max_rounds = options[:max_rounds] || 3
					@round_duration = options[:round_duration] || 600
					@current_round_end_time = nil

					Array(positions).each { |p| add_position(p) }

					register_events
				end

				def start(initial_context = {})
					return false unless ready?
					return false if @topic.nil?

					@state = :active
					@started_at = Time.now
					@current_round = 1
					@current_round_end_time = Time.now + @round_duration

					context = {
						type: :conflict,
						started_at: @started_at,
						supervisor: @supervisor,
						agents: @agents.keys,
						topic: @topic,
						positions: @positions.keys,
						current_round: @current_round,
						max_rounds: @max_rounds,
						round_ends_at: @current_round_end_time
					}.merge(initial_context)

					publish_event(:interaction_started, context)
					announce_debate_structure
					start_round(1)
					true
				end

				def stop
					return false unless active?

					finalize_round if @current_round > 0 && @current_round <= @max_rounds
					final_evaluation = evaluate_debate

					publish_event(:interaction_stopped, {
						type: :conflict,
						stopped_at: Time.now,
						duration: Time.now - (@started_at || Time.now),
						final_round: @current_round,
						evaluation: final_evaluation
					})

					@state = :completed
					@completed_at = Time.now
					true
				end

				def add_position(position, agent = nil)
					position_id = position.is_a?(Hash) ? position[:id] : position.to_s

					@positions[position_id] = {
						id: position_id,
						description: position.is_a?(Hash) ? position[:description] : position.to_s,
						agents: []
					}

					assign_agent_to_position(agent, position_id) if agent
					position_id
				end

				def assign_agent_to_position(agent, position_id)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id)
					return false unless @positions.key?(position_id)

					@positions.each_value { |p| p[:agents].delete(agent_id) }
					@positions[position_id][:agents] << agent_id

					notify_agent(agent_id, :position_assigned, {
						position_id: position_id,
						position_description: @positions[position_id][:description],
						topic: @topic
					})

					true
				end

				def submit_argument(agent, argument)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id) && active?
					return false unless valid_argument?(argument)

					position_id = get_agent_position(agent_id)
					return false unless position_id

					argument_id = "arg_#{@arguments.size + 1}"

					full_argument = argument.merge(
						id: argument_id,
						agent_id: agent_id,
						position_id: position_id,
						round: @current_round,
						timestamp: Time.now,
						responses: []
					)

					@arguments[argument_id] = full_argument

					publish_event(:argument_submitted, {
						argument_id: argument_id,
						agent_id: agent_id,
						position_id: position_id,
						claim: argument[:claim]
					})

					broadcast_message({ type: :new_argument, argument: full_argument.reject { |k, _| k == :responses } })

					argument_id
				end

				def submit_counter_argument(agent, parent_argument_id, counter_argument)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id) && active?
					return false unless @arguments.key?(parent_argument_id)
					return false unless valid_argument?(counter_argument)

					position_id = get_agent_position(agent_id)
					return false unless position_id

					parent_position = @arguments[parent_argument_id][:position_id]
					if parent_position == position_id
						notify_agent(agent_id, :error, { message: "Cannot counter arguments from your own position" })
						return false
					end

					counter_id = "arg_#{@arguments.size + 1}"

					full_counter = counter_argument.merge(
						id: counter_id,
						agent_id: agent_id,
						position_id: position_id,
						parent_id: parent_argument_id,
						round: @current_round,
						timestamp: Time.now,
						responses: []
					)

					@arguments[counter_id] = full_counter
					@arguments[parent_argument_id][:responses] << counter_id

					publish_event(:counter_argument_submitted, {
						argument_id: counter_id,
						parent_id: parent_argument_id,
						agent_id: agent_id,
						position_id: position_id,
						claim: counter_argument[:claim]
					})

					broadcast_message({ type: :new_counter_argument, argument: full_counter.reject { |k, _| k == :responses }, parent_id: parent_argument_id })

					counter_id
				end

				def submit_evidence(agent, argument_id, evidence_data)
					agent_id = resolve_id(agent)
					return false unless @agents.key?(agent_id) && active?
					return false unless @arguments.key?(argument_id)
					return false unless valid_evidence?(evidence_data)

					position_id = get_agent_position(agent_id)
					return false unless position_id

					unless @arguments[argument_id][:position_id] == position_id
						notify_agent(agent_id, :error, { message: "Cannot submit evidence for arguments outside your position" })
						return false
					end

					evidence_id = "evid_#{@evidence.size + 1}"

					full_evidence = evidence_data.merge(
						id: evidence_id,
						argument_id: argument_id,
						agent_id: agent_id,
						position_id: position_id,
						round: @current_round,
						timestamp: Time.now,
						credibility: evidence_data[:credibility] || 0.5
					)

					@evidence[evidence_id] = full_evidence

					publish_event(:evidence_submitted, {
						evidence_id: evidence_id,
						argument_id: argument_id,
						agent_id: agent_id,
						position_id: position_id,
						source: evidence_data[:source]
					})

					broadcast_message({ type: :new_evidence, evidence: full_evidence, argument_id: argument_id })
					evidence_id
				end

				def get_argument_tree
					@arguments.values
						.select { |arg| !arg.key?(:parent_id) }
						.map { |root| build_argument_branch(root) }
				end

				def next_round
					return false unless active? && @current_round < @max_rounds

					finalize_round
					@current_round += 1
					start_round(@current_round)
					true
				end

				def evaluate_debate
					evaluations = {}

					@positions.each do |position_id, _|
						args = @arguments.values.select { |a| a[:position_id] == position_id }
						evids = @evidence.values.select { |e| e[:position_id] == position_id }

						scores = {
							logical_consistency: calculate_logical_consistency(args),
							evidence_quality: calculate_evidence_quality(evids),
							relevance: calculate_relevance(args, evids),
							persuasiveness: calculate_persuasiveness(args, evids)
						}

						total = scores.sum { |criterion, score| score * (@evaluation_criteria[criterion] || 0.25) }

						evaluations[position_id] = { individual_scores: scores, total_score: total, rank: nil }
					end

					evaluations
						.to_a
						.sort_by { |_, e| -e[:total_score] }
						.each_with_index { |(pid, _), i| evaluations[pid][:rank] = i + 1 }

					evaluations
				end

				def requires_supervisor_approval? = true

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def register_events
					@event_handlers[:argument_submitted] = [method(:handle_argument_submitted)]
					@event_handlers[:counter_argument_submitted] = [method(:handle_counter_argument_submitted)]
					@event_handlers[:evidence_submitted] = [method(:handle_evidence_submitted)]
					@event_handlers[:round_timer] = [method(:handle_round_timer)]
				end

				def notify_agent(agent_id, event_type, data)
					agent = get_agent(agent_id.to_s)
					agent&.receive_message(
						from: "interaction",
						content: event_type.to_s,
						metadata: { event_type: event_type, data: data }
					)
				end

				def announce_debate_structure
					broadcast_message({
						type: :debate_structure,
						topic: @topic,
						positions: @positions,
						evaluation_criteria: @evaluation_criteria,
						max_rounds: @max_rounds,
						round_duration: @round_duration,
						rules: [
							"Each agent must defend their assigned position",
							"Counter-arguments must address specific claims",
							"Evidence must be relevant and credible",
							"Evaluation is based on the provided criteria"
						]
					})
				end

				def start_round(round_number)
					@current_round = round_number
					@current_round_end_time = Time.now + @round_duration

					message = {
						type: :round_started,
						round: round_number,
						max_rounds: @max_rounds,
						ends_at: @current_round_end_time,
						duration: @round_duration
					}

					broadcast_message(message)
					publish_event(:round_started, message)
					true
				end

				def finalize_round
					message = {
						type: :round_ended,
						round: @current_round,
						max_rounds: @max_rounds,
						arguments_count: @arguments.values.count { |a| a[:round] == @current_round },
						evidence_count: @evidence.values.count { |e| e[:round] == @current_round }
					}

					broadcast_message(message)
					publish_event(:round_ended, message)

					if @current_round < @max_rounds
						round_eval = evaluate_round(@current_round)
						broadcast_message({ type: :round_evaluation, round: @current_round, evaluation: round_eval })
					end

					true
				end

				def evaluate_round(round)
					@positions.each_with_object({}) do |(position_id, _), evaluations|
						args = @arguments.values.select { |a| a[:position_id] == position_id && a[:round] == round }
						evids = @evidence.values.select { |e| e[:position_id] == position_id && e[:round] == round }
						counter_count = args.count { |a| a.key?(:parent_id) }

						evaluations[position_id] = {
							argument_count: args.size,
							counter_argument_count: counter_count,
							evidence_count: evids.size,
							score: (args.size * 1.0) + (counter_count * 1.5) + (evids.size * 2.0)
						}
					end
				end

				def calculate_logical_consistency(arguments)
					return 0.0 if arguments.empty?

					countered = arguments.count { |a| a[:responses]&.any? }
					[1.0 - (countered.to_f / arguments.size * 0.5), 1.0].min
				end

				def calculate_evidence_quality(evidence)
					return 0.0 if evidence.empty?

					evidence.sum { |e| e[:credibility] || 0.5 } / evidence.size.to_f
				end

				def calculate_relevance(arguments, evidence)
					return 0.0 if arguments.empty?

					supported_arg_ids = evidence.map { |e| e[:argument_id] }
					supported = arguments.count { |a| supported_arg_ids.include?(a[:id]) }
					[supported.to_f / arguments.size, 1.0].min
				end

				def calculate_persuasiveness(arguments, evidence)
					return 0.0 if arguments.empty?

					total_words = arguments.sum { |a| a[:reasoning].to_s.split.size }
					complexity = [total_words.to_f / arguments.size / 100.0, 1.0].min
					[complexity * 0.6 + calculate_relevance(arguments, evidence) * 0.4, 1.0].min
				end

				def get_agent_position(agent_id)
					@positions.each { |pid, pos| return pid if pos[:agents].include?(agent_id) }
					nil
				end

				def valid_argument?(argument)
					argument.is_a?(Hash) &&
					argument[:claim].is_a?(String) && !argument[:claim].empty? &&
					argument[:reasoning].is_a?(String) && !argument[:reasoning].empty?
				end

				def valid_evidence?(evidence)
					evidence.is_a?(Hash) &&
					evidence[:source].is_a?(String) && !evidence[:source].empty? &&
					evidence[:content].is_a?(String) && !evidence[:content].empty?
				end

				def build_argument_branch(argument)
					branch = argument.dup
					if argument[:responses]&.any?
						branch[:responses] = argument[:responses].filter_map { |id| build_argument_branch(@arguments[id]) if @arguments[id] }
					end
					branch[:evidence] = @evidence.values.select { |e| e[:argument_id] == argument[:id] }
					branch
				end

				def handle_argument_submitted(event)
					log_event(:info, "Argument submitted", event)
					notify_supervisor(:argument_submitted, event) if @supervisor
					true
				end

				def handle_counter_argument_submitted(event)
					log_event(:info, "Counter-argument submitted", event)
					notify_supervisor(:counter_argument_submitted, event) if @supervisor
					true
				end

				def handle_evidence_submitted(event)
					log_event(:info, "Evidence submitted", event)
					notify_supervisor(:evidence_submitted, event) if @supervisor
					true
				end

				def handle_round_timer(_event)
					return true unless @current_round_end_time && Time.now >= @current_round_end_time

					@current_round < @max_rounds ? next_round : stop
					true
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
