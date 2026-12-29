module Vybz::AI::Tools
	# Intent-to-action mapping tool for LLM agents.
	# Dynamically loads & compresses reaper_actions.rb, provides semantic search.
	#
	#   Vybz::AI::Tools::ReaperActionTool.search("mute track 5")
	#   => [{ description: "Track: Toggle mute for track 05", action_id: 54, ... }]
	module ReaperActionTool
		extend self

		TEMPLATES = [
			{ re: /toggle\s+(mute|solo|fx\s*bypass|record\s*arm)\s+(?:for\s+)?track\s+(\d+)/i, fmt: "Track: Toggle %s for track %02d", bases: { "mute" => 22, "solo" => 23, "fx bypass" => 24, "record arm" => 25 }, step: 8 },
			{ re: /select\s+track\s+(\d+)/i, fmt: "Track: Select track %02d", base: 40939, step: 1 },
			{ re: /(?:select\s+(?:all\s+)?tracks?\s+in\s+)?group\s+(\d+)/i, fmt: "Group: Select all tracks in group %02d", base: 40804, step: 1 },
			{ re: /enable\s+group\s+(\d+)/i, fmt: "Group: Enable group %02d", base: 42511, step: 1 },
			{ re: /go\s+to\s+marker\s+(\d+)/i, fmt: "Markers: Go to marker %02d", base: 40161, step: 1 },
			{ re: /toggle\s+channel\s+(\d+)/i, fmt: "Channel: Toggle channel %02d", base: 40643, step: 1 },
			{ re: /show\s+only\s+channel\s+(\d+)/i, fmt: "Channel: Show only channel %02d", base: 40675, step: 1 },
			{ re: /set\s+channel\s+(?:for\s+new\s+events\s+)?to\s+(\d+)/i, fmt: "Set channel for new events to %02d", base: 40707, step: 1 },
			{ re: /set\s+events\s+to\s+channel\s+(\d+)/i, fmt: "Edit: Set events to channel %02d", base: 40611, step: 1 },
			{ re: /select\s+fx\s+envelope\s+(\d+)/i, fmt: "Track: Select FX envelope %02d", base: 41142, step: 1 },
			{ re: /switch\s+to\s+project\s+tab\s+(\d+)/i, fmt: "Project tabs: Switch to project tab %02d", base: 40846, step: 1 },
		].freeze

		@actions = nil
		@keyword_index = nil

		def load!
			return if @actions
			require_relative "reaper_actions"
			raw = Vybz::AI::Tools::ReaperActions.all_actions
			# all_actions uses flatten! which flattens pairs into a flat list
			pairs = raw.each_slice(2).to_a
			@actions = deduplicate(pairs)
			build_index
		end

		def search(query, limit: 10)
			load!
			tokens = query.downcase.scan(/[a-z0-9]+/)
			return [] if tokens.empty?

			# Check templates first for parameterized matches
			TEMPLATES.each do |tmpl|
				m = query.match(tmpl[:re])
				next unless m
				n = m.captures.last.to_i
				if tmpl[:bases]
					prop = m[1].downcase
					base = tmpl[:bases][prop]
					next unless base
					id = base + (n - 1) * tmpl[:step]
				else
					id = tmpl[:base] + (n - 1) * tmpl[:step]
				end
				desc = tmpl[:fmt] % (tmpl[:bases] ? [prop, n] : [n])
				return [{ description: desc, action_id: id, context: :main, osc: "/action #{id}", reascript: "reaper.Main_OnCommand(#{id}, 0)" }]
			end

			# Keyword search against unique actions
			scored = @actions.map do |desc, id, ctx|
				dt = desc.downcase
				score = tokens.count { |t| dt.include?(t) }
				next nil if score == 0
				{ description: desc, action_id: id, context: ctx, score: score,
					osc: "/action #{id}",
					reascript: reascript_for(ctx, id) }
			end.compact

			scored.sort_by { |s| -s[:score] }.first(limit).each { |s| s.delete(:score) }
		end

		private

		def deduplicate(pairs)
			seen = {}
			pairs.each_with_object([]) do |pair, arr|
				desc, id = pair
				next if seen.key?(desc)
				seen[desc] = true
				id = id.to_i
				ctx = classify(desc, id)
				arr << [desc, id, ctx]
			end
		end

		def classify(desc, id)
			$stderr.puts "classify: desc=#{desc.inspect} (#{desc.class}), id=#{id.inspect} (#{id.class})"
			return :media_explorer if desc.match?(/Media explorer|Browser|shortcut/i)
			return :midi_event_list if desc.match?(/Event list|sysex/i)
			return :midi_inline_editor if desc.match?(/Inline editor/i)
			return :midi_editor if desc.match?(/MIDI|note|CC|channel|velocity|piano|drum|notation/i)
			:main
		end

		def build_index
			@keyword_index = {}
			@actions.each do |desc, id, ctx|
				desc.downcase.scan(/[a-z0-9]+/).each do |token|
					(@keyword_index[token] ||= []) << [desc, id, ctx]
				end
			end
		end

		def reascript_for(ctx, id)
			case ctx
			when :midi_editor then "reaper.MIDIEditor_OnCommand(reaper.MIDIEditor_GetActive(), #{id})"
			when :media_explorer then "reaper.MediaExplorer_OnCommand(#{id})"
			else "reaper.Main_OnCommand(#{id}, 0)"
			end
		end
	end
end
