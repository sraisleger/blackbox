module Blackbox
	module Work
		module Interactions
			class Conversational < Base

				POSITIVE_WORDS = %w[good great excellent amazing wonderful agree yes like love].freeze
				NEGATIVE_WORDS = %w[bad terrible awful hate dislike disagree no never wrong].freeze

				attr_reader :moderator, :participants

				def self.desc
					"A Conversational Interaction utilizes structured dialogue as the primary mechanism " \
					"for optimization and decision-making. Unlike narrative interactions which prioritize " \
					"story coherence, conversational interactions prioritize dialectic progress — using " \
					"discussion, debate, and consensus-building to refine ideas and reach conclusions."
				end

				def initialize(workspace:, moderator: nil, context: {})
					super(supervisor: moderator, workspace: workspace, context: context)

					@moderator = moderator
					@participants = []
					@conversation_history = []
					@topics = []
					@sentiment_tracker = {}

					@context[:interaction_type] = :conversational
					@context[:participant_ids] = []
					@context[:has_moderator] = !moderator.nil?

					add_agent(moderator, :moderator) if moderator

					setup_event_listeners
				end

				def add_participant(agent, role = nil)
					agent_id = resolve_id(agent)

					add_agent(agent, role || :participant)
					@participants << agent unless @participants.include?(agent)
					@context[:participant_ids] << agent_id unless @context[:participant_ids].include?(agent_id)

					@sentiment_tracker[agent_id] = {
						participation_level: 0,
						sentiment: :neutral,
						topics_engaged: []
					}

					publish_event(:participant_joined, { participant_id: agent_id })
					agent
				end

				def remove_participant(agent)
					# Moderator cannot be removed
					return false if @moderator && agent == @moderator

					agent_id = resolve_id(agent)
					@participants.delete(agent)
					@context[:participant_ids].delete(agent_id)
					@sentiment_tracker.delete(agent_id)
					remove_agent(agent)

					publish_event(:participant_left, { participant_id: agent_id })
					true
				end

				def record_message(from_agent, content, metadata = {})
					from_id = resolve_id(from_agent)

					message = {
						id: SecureRandom.uuid,
						from: from_id,
						content: content,
						timestamp: Time.now,
						metadata: metadata,
						topics: extract_topics(content),
						sentiment: analyze_sentiment(content),
						references: identify_references(content)
					}

					@conversation_history << message
					update_participant_metrics(from_id, message)
					update_topics(message[:topics])

					broadcast_to_participants(from_id, content, metadata) unless metadata[:private]

					publish_event(:message_recorded, {
						message_id: message[:id],
						from: from_id,
						topics: message[:topics]
					})

					message[:id]
				end

				def set_topic(topic, metadata = {})
					return false if topic.to_s.strip.empty?

					existing = @topics.find { |t| t[:name].downcase == topic.downcase }

					if existing
						existing[:last_active] = Time.now
						existing[:metadata].merge!(metadata) if metadata.any?
						publish_event(:topic_updated, { topic: topic })
					else
						topic_record = {
							name: topic,
							created_at: Time.now,
							last_active: Time.now,
							message_count: 0,
							metadata: metadata
						}
						@topics << topic_record
						publish_event(:topic_created, { topic: topic })
					end

					true
				end

				def get_conversation_history(since: nil, participant: nil, topic: nil, limit: 100)
					history = @conversation_history
					history = history.select { |m| m[:timestamp] >= since } if since
					history = history.select { |m| m[:from] == resolve_id(participant) } if participant
					history = history.select { |m| m[:topics].include?(topic) } if topic
					history.sort_by { |m| m[:timestamp] }.reverse.first(limit)
				end

				def get_active_topics(limit = 5)
					@topics.sort_by { |t| t[:last_active] }.reverse.first(limit)
				end

				def get_participant_metrics(participant = nil)
					participant ? @sentiment_tracker[resolve_id(participant)] || {} : @sentiment_tracker
				end

				def summarize_conversation(topic = nil)
					messages = topic ?
						get_conversation_history(topic: topic).sort_by { |m| m[:timestamp] } :
						@conversation_history.sort_by { |m| m[:timestamp] }

					return "No conversation to summarize" if messages.empty?

					participants = messages.map { |m| m[:from] }.uniq
					topic_counts = Hash.new(0)
					messages.each { |m| m[:topics].each { |t| topic_counts[t] += 1 } }
					top_topics = topic_counts.sort_by { |_, c| -c }.first(3).map { |t, _| t }

					summary = {
						duration: messages.last[:timestamp] - messages.first[:timestamp],
						message_count: messages.size,
						participant_count: participants.size,
						top_topics: top_topics,
						start_time: messages.first[:timestamp],
						end_time: messages.last[:timestamp]
					}

					publish_event(:conversation_summarized, { summary: summary })
					summary
				end

				def broadcast_system_message(content, metadata = {})
					@participants.each do |participant|
						handle_message(
							from: "system",
							to: resolve_id(participant),
							content: content,
							metadata: metadata.merge(system: true)
						)
					end
					true
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def extract_topics(content)
					existing_matches = @topics
						.select { |t| content.downcase.include?(t[:name].downcase) }
						.map { |t| t[:name] }

					hashtags = content.scan(/#(\w+)/).flatten
					(existing_matches + hashtags).uniq
				end

				def analyze_sentiment(content)
					lower = content.downcase
					pos = POSITIVE_WORDS.sum { |w| lower.scan(/\b#{w}\b/).size }
					neg = NEGATIVE_WORDS.sum { |w| lower.scan(/\b#{w}\b/).size }
					pos > neg ? :positive : neg > pos ? :negative : :neutral
				end

				def identify_references(content)
					refs = []

					content.scan(/ref:(\w+)/).flatten.each do |ref_id|
						refs << ref_id if @conversation_history.any? { |m| m[:id] == ref_id }
					end

					@conversation_history.each do |message|
						if content.include?(message[:content]) && content != message[:content]
							refs << message[:id]
						end
					end

					refs.uniq
				end

				def update_participant_metrics(participant_id, message)
					return unless @sentiment_tracker.key?(participant_id)

					metrics = @sentiment_tracker[participant_id]
					metrics[:participation_level] += 1
					metrics[:sentiment] = message[:sentiment]

					message[:topics].each do |topic|
						metrics[:topics_engaged] << topic unless metrics[:topics_engaged].include?(topic)
					end
				end

				def update_topics(message_topics)
					message_topics.each do |topic|
						existing = @topics.find { |t| t[:name].downcase == topic.downcase }
						if existing
							existing[:last_active] = Time.now
							existing[:message_count] += 1
						else
							set_topic(topic)
						end
					end
				end

				def broadcast_to_participants(from_id, content, metadata)
					@participants.each do |participant|
						next if resolve_id(participant) == from_id

						handle_message(
							from: from_id,
							to: resolve_id(participant),
							content: content,
							metadata: metadata
						)
					end
				end

				def setup_event_listeners
					on(:topic_created) do |event_data|
						topic = event_data[:data][:topic]
						if @moderator&.respond_to?(:receive_message)
							@moderator.receive_message(
								from: "system",
								content: "New topic started: #{topic}",
								metadata: { event_type: :new_topic, topic: topic }
							)
						end
					end

					on(:message_recorded) do |event_data|
						from_id = event_data[:data][:from]
						message_id = event_data[:data][:message_id]

						message = @conversation_history.find { |m| m[:id] == message_id }
						next unless message

						metrics = @sentiment_tracker[from_id]
						next unless metrics

						if @moderator&.respond_to?(:receive_message) &&
							metrics[:sentiment] != message[:sentiment] &&
							(metrics[:sentiment] != :neutral && message[:sentiment] != :neutral) &&
							metrics[:sentiment] != message[:sentiment]

							@moderator.receive_message(
								from: "system",
								content: "Significant sentiment shift detected from #{from_id}",
								metadata: {
									event_type: :sentiment_shift,
									participant: from_id,
									previous: metrics[:sentiment],
									current: message[:sentiment]
								}
							)
						end
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
