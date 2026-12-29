module Blackbox
	module Work
		module Interactions
			class Narrative < Base

				attr_reader :narrator, :characters, :narrative_type

				VALID_NARRATIVE_TYPES = %i[story script graphic_novel roleplaying].freeze

				def self.desc
					"A Narrative Interaction structures events and agent actions into a coherent story or script. " \
					"Unlike interactions that optimize for efficiency or logical correctness, " \
					"this optimizes for narrative consistency, dramatic arc, and character development. " \
					"Used in simulations, role-playing scenarios, or content generation where the " \
					"experience of unfolding events is the primary metric of success."
				end

				def initialize(narrator:, workspace:, narrative_type: :story, context: {})
					super(supervisor: narrator, workspace: workspace, context: context)

					@narrator = narrator
					@characters = []
					@narrative_type = VALID_NARRATIVE_TYPES.include?(narrative_type.to_sym) ?
						narrative_type.to_sym : :story

					@context[:interaction_type] = :narrative
					@context[:narrator_id] = resolve_id(narrator)
					@context[:character_ids] = []
					@context[:narrative_type] = @narrative_type

					add_agent(narrator, :narrator)

					@narrative_elements = { scenes: [], events: [], plot_points: [], current_scene: nil }
					@character_states = {}

					setup_event_listeners
				end

				def add_character(agent, character_details = {})
					agent_id = resolve_id(agent)

					add_agent(agent, :character)
					@characters << agent unless @characters.include?(agent)
					@context[:character_ids] << agent_id unless @context[:character_ids].include?(agent_id)

					@character_states[agent_id] = {
						name: character_details[:name] || agent_id,
						type: character_details[:type] || :protagonist,
						capabilities: character_details[:capabilities] || [],
						background: character_details[:background] || "",
						state: character_details[:initial_state] || "neutral",
						relationships: {},
						scene_participation: [],
						dialogue_count: 0
					}

					publish_event(:character_added, {
						character_id: agent_id,
						character_type: @character_states[agent_id][:type],
						name: @character_states[agent_id][:name]
					})

					agent
				end

				def remove_character(agent)
					agent_id = resolve_id(agent)
					@characters.delete(agent)
					@context[:character_ids].delete(agent_id)
					@character_states.delete(agent_id)
					remove_agent(agent)

					publish_event(:character_removed, { character_id: agent_id })
					true
				end

				def trigger_event(event_type, payload = {}, metadata = {})
					event = {
						type: event_type,
						payload: payload,
						metadata: metadata.merge(timestamp: Time.now, source: :interaction)
					}

					process_event(event)
					@event_bus.publish(event_type.to_s, event) if active? && @event_bus&.respond_to?(:publish)
					true
				end

				def create_scene(title, description, participants = [], metadata = {})
					scene_id = SecureRandom.uuid
					scene_number = @narrative_elements[:scenes].size + 1
					participant_ids = participants.map { |p| resolve_id(p) }

					scene = {
						id: scene_id,
						number: scene_number,
						title: title,
						description: description,
						participants: participant_ids,
						events: [],
						started_at: Time.now,
						ended_at: nil,
						metadata: metadata || {}
					}

					@narrative_elements[:scenes] << scene
					@narrative_elements[:current_scene] = scene

					participant_ids.each do |pid|
						@character_states[pid][:scene_participation] << scene_id if @character_states.key?(pid)
					end

					scene_intro = format_scene_intro(scene_number, title, description, participants)

					participant_ids.each do |pid|
						handle_message(
							from: @context[:narrator_id],
							to: pid,
							content: scene_intro,
							metadata: { scene_id: scene_id, event_type: :scene_start }
						)
					end

					publish_event(:scene_created, {
						scene_id: scene_id,
						title: title,
						participants: participant_ids
					})

					scene_id
				end

				def end_scene(scene_id = nil)
					scene_id ||= @narrative_elements[:current_scene]&.dig(:id)
					return false unless scene_id

					scene = @narrative_elements[:scenes].find { |s| s[:id] == scene_id }
					return false unless scene

					scene[:ended_at] = Time.now
					@narrative_elements[:current_scene] = nil if @narrative_elements[:current_scene]&.dig(:id) == scene_id

					scene_outro = format_scene_outro(scene[:number], scene[:title])
					scene[:participants].each do |participant_id|
						handle_message(
							from: @context[:narrator_id],
							to: participant_id,
							content: scene_outro,
							metadata: { scene_id: scene_id, event_type: :scene_end }
						)
					end

					publish_event(:scene_ended, {
						scene_id: scene_id,
						duration: scene[:ended_at] - scene[:started_at]
					})

					true
				end

				def record_dialogue(character, content, metadata = {})
					character_id = resolve_id(character)
					return false unless @character_states.key?(character_id)

					current_scene = @narrative_elements[:current_scene]
					return false unless current_scene
					return false unless current_scene[:participants].include?(character_id)

					dialogue = format_dialogue(character_id, content)
					event_id = SecureRandom.uuid

					dialogue_event = {
						id: event_id,
						type: :dialogue,
						character_id: character_id,
						raw_content: content,
						formatted_content: dialogue,
						timestamp: Time.now,
						metadata: metadata || {}
					}

					current_scene[:events] << dialogue_event
					@narrative_elements[:events] << dialogue_event.merge(scene_id: current_scene[:id])
					@character_states[character_id][:dialogue_count] += 1

					(current_scene[:participants] - [character_id]).each do |pid|
						handle_message(
							from: character_id,
							to: pid,
							content: dialogue,
							metadata: { event_type: :dialogue, scene_id: current_scene[:id], event_id: event_id }
						)
					end

					if character_id != @context[:narrator_id]
						handle_message(
							from: character_id,
							to: @context[:narrator_id],
							content: dialogue,
							metadata: { event_type: :dialogue, scene_id: current_scene[:id], event_id: event_id }
						)
					end

					publish_event(:dialogue_recorded, {
						event_id: event_id,
						character_id: character_id,
						scene_id: current_scene[:id]
					})

					event_id
				end

				def record_narration(content, metadata = {})
					current_scene = @narrative_elements[:current_scene]
					return false unless current_scene

					narration = format_narration(content)
					event_id = SecureRandom.uuid

					narration_event = {
						id: event_id,
						type: :narration,
						raw_content: content,
						formatted_content: narration,
						timestamp: Time.now,
						metadata: metadata || {}
					}

					current_scene[:events] << narration_event
					@narrative_elements[:events] << narration_event.merge(scene_id: current_scene[:id])

					current_scene[:participants].each do |participant_id|
						handle_message(
							from: @context[:narrator_id],
							to: participant_id,
							content: narration,
							metadata: { event_type: :narration, scene_id: current_scene[:id], event_id: event_id }
						)
					end

					publish_event(:narration_recorded, { event_id: event_id, scene_id: current_scene[:id] })
					event_id
				end

				def record_action(character, action, metadata = {})
					character_id = resolve_id(character)
					return false unless @character_states.key?(character_id)

					current_scene = @narrative_elements[:current_scene]
					return false unless current_scene
					return false unless current_scene[:participants].include?(character_id)

					formatted_action = format_action(character_id, action)
					event_id = SecureRandom.uuid

					action_event = {
						id: event_id,
						type: :action,
						character_id: character_id,
						raw_content: action,
						formatted_content: formatted_action,
						timestamp: Time.now,
						metadata: metadata || {}
					}

					current_scene[:events] << action_event
					@narrative_elements[:events] << action_event.merge(scene_id: current_scene[:id])

					(current_scene[:participants] - [character_id]).each do |pid|
						handle_message(
							from: character_id,
							to: pid,
							content: formatted_action,
							metadata: { event_type: :action, scene_id: current_scene[:id], event_id: event_id }
						)
					end

					if character_id != @context[:narrator_id]
						handle_message(
							from: character_id,
							to: @context[:narrator_id],
							content: formatted_action,
							metadata: { event_type: :action, scene_id: current_scene[:id], event_id: event_id }
						)
					end

					publish_event(:action_recorded, {
						event_id: event_id,
						character_id: character_id,
						scene_id: current_scene[:id]
					})

					event_id
				end

				def add_plot_point(title, description, importance = :regular)
					plot_point = {
						id: SecureRandom.uuid,
						title: title,
						description: description,
						importance: importance,
						timestamp: Time.now,
						scene_id: @narrative_elements[:current_scene]&.dig(:id)
					}

					@narrative_elements[:plot_points] << plot_point

					publish_event(:plot_point_added, {
						plot_point_id: plot_point[:id],
						title: title,
						importance: importance
					})

					if importance == :major && @narrator.respond_to?(:receive_message)
						@narrator.receive_message(
							from: "system",
							content: "Major plot point: #{title}",
							metadata: { event_type: :major_plot_point, plot_point_id: plot_point[:id] }
						)
					end

					plot_point[:id]
				end

				def update_character_relationship(character1, character2, relationship_type, strength = 1)
					char1_id = resolve_id(character1)
					char2_id = resolve_id(character2)

					return false unless @character_states.key?(char1_id) && @character_states.key?(char2_id)

					rel = { type: relationship_type, strength: strength, last_updated: Time.now }
					@character_states[char1_id][:relationships][char2_id] = rel
					@character_states[char2_id][:relationships][char1_id] = rel

					publish_event(:relationship_updated, {
						characters: [char1_id, char2_id],
						relationship_type: relationship_type,
						strength: strength
					})

					true
				end

				def get_narrative_summary
					summary = {
						type: @narrative_type,
						scenes: @narrative_elements[:scenes].size,
						characters: @characters.size,
						plot_points: @narrative_elements[:plot_points].size,
						major_plot_points: @narrative_elements[:plot_points].select { |p| p[:importance] == :major },
						duration: @narrative_elements[:scenes].empty? ? 0 : Time.now - @narrative_elements[:scenes].first[:started_at],
						status: @narrative_elements[:current_scene] ? :in_progress : :between_scenes
					}

					publish_event(:narrative_summarized, { summary: summary })
					summary
				end

				def export_narrative(format = :text)
					case format
					when :text then export_as_text
					when :script then export_as_script
					when :json then export_as_json
					else export_as_text
					end
				end

				def call(pipeline_context = nil)
					return super(pipeline_context) if pipeline_context

					start
					self
				end

				private

				def format_scene_intro(number, title, description, participants)
					char_names = participants.map { |p| @character_states[resolve_id(p)]&.dig(:name) || "Unknown" }

					case @narrative_type
					when :script
						"SCENE #{number}: #{title}\n\n#{description}\n\nPresent: #{char_names.join(', ')}"
					when :graphic_novel
						"[PANEL DESCRIPTION: Scene #{number} - #{title}]\n#{description}\n"
					else
						"# #{title}\n\n#{description}"
					end
				end

				def format_scene_outro(number, title)
					case @narrative_type
					when :script then "END SCENE #{number}: #{title}"
					when :graphic_novel then "[END OF SCENE #{number}]"
					else "# End of #{title}"
					end
				end

				def format_dialogue(character_id, content)
					name = @character_states[character_id][:name]
					case @narrative_type
					when :script then "#{name}: #{content}"
					when :graphic_novel then "[SPEECH BUBBLE - #{name}] #{content}"
					else "\"#{content}\" said #{name}."
					end
				end

				def format_narration(content)
					case @narrative_type
					when :script then "[NARRATION] #{content}"
					when :graphic_novel then "[CAPTION BOX] #{content}"
					else content
					end
				end

				def format_action(character_id, action)
					name = @character_states[character_id][:name]
					case @narrative_type
					when :script then "[#{name} #{action}]"
					when :graphic_novel then "[ACTION - #{name} #{action}]"
					else "#{name} #{action}."
					end
				end

				def export_as_text
					output = ""
					@narrative_elements[:scenes].each do |scene|
						output << "## #{scene[:title]}\n\n#{scene[:description]}\n\n"
						scene[:events].sort_by { |e| e[:timestamp] }.each { |e| output << "#{e[:formatted_content]}\n\n" }
						output << "---\n\n"
					end
					output
				end

				def export_as_script
					author = @context[:author] || "Unknown Author"
					output = "Format: Short\nAuthor: #{author}\n\nCHARACTERS:\n"
					@character_states.each { |_, s| output << "#{s[:name].upcase} - #{s[:background]}\n" }
					output << "\n"

					@narrative_elements[:scenes].each do |scene|
						output << "INT/EXT. #{scene[:title]} - DAY/NIGHT\n\n#{scene[:description]}\n\n"
						scene[:events].sort_by { |e| e[:timestamp] }.each do |event|
							case event[:type]
							when :dialogue
								char_name = (@character_states[event[:character_id]]&.dig(:name) || "Unknown").upcase
								output << "#{char_name}\n#{event[:raw_content]}\n\n"
							when :action, :narration
								output << "#{event[:formatted_content]}\n\n"
							end
						end
						output << "\n"
					end

					output
				end

				def export_as_json
					require 'json'
					{
						narrative_type: @narrative_type,
						characters: @character_states,
						scenes: @narrative_elements[:scenes],
						plot_points: @narrative_elements[:plot_points]
					}.to_json
				end

				def setup_event_listeners
					on(:dialogue_recorded) do |event_data|
						character_id = event_data[:data][:character_id]
						scene_id = event_data[:data][:scene_id]
						scene = @narrative_elements[:scenes].find { |s| s[:id] == scene_id }
						next unless scene

						scene[:participants].each do |other_id|
							next if other_id == character_id
							next unless @character_states.key?(other_id) && @character_states.key?(character_id)

							rel = @character_states[character_id][:relationships][other_id]

							if rel
								update_character_relationship(character_id, other_id, rel[:type], [rel[:strength] + 0.1, 10].min)
							else
								update_character_relationship(character_id, other_id, :neutral, 1)
							end
						end
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
