module Blackbox
	module Wired
		module Agents
			class Automaton < Blackbox::Wired::Agent
				
				def initialize(id: nil, name: nil, workspace: nil, profile: nil, ruleset: [])
					super(id: id, name: name, workspace: workspace, profile: profile)
					@ruleset = ruleset
				end
				
				# Overrides any LLM capabilities. Fully deterministic responses.
				def evaluate_next_action(tick_context)
					action = @ruleset.find { |rule| rule.matches?(tick_context) }
					
					if action
						Blackbox::Wired::Events::EventStore.append(
						"wired.events",
						event_type: "automaton_action_executed",
						payload: { agent_id: @id, action: action.name }
						)
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
