module Blackbox
  module VaultRace
    module ActionRouter
      class << self
        def apply!(engine, agent, action)
          return if action.type == :wait

          case action.type
          when :move
            result = engine.move_agent!(agent, action.target)
            log_result(engine, agent, action, result)
          when :inspect
            result = engine.inspect_object!(action.target, agent.id)
            log_result(engine, agent, action, result)
          when :combine
            item_a, item_b = action.args
            result = engine.combine_items!(item_a, item_b, agent.id)
            log_result(engine, agent, action, result)
          when :share_clue
            result = engine.share_clue!(action.target, agent.id)
            log_result(engine, agent, action, result)
          when :attempt
            result = engine.attempt_puzzle!(action.target, action.args, agent.id)
            log_result(engine, agent, action, result)
          when :request_hint
            result = engine.use_hint!(action.target, agent.id)
            log_result(engine, agent, action, result)
          else
            { error: "unknown action type: #{action.type}" }
          end
        end

        private

        def log_result(engine, agent, action, result)
          EventBus.publish('vault_race.action_result', {
            team_id: engine.team_id,
            agent_id: agent.id,
            action: action.to_s,
            result: result,
            tick: engine.tick
          })
        end
      end
    end
  end
end
