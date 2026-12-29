module Blackbox
  module VaultRace
    module VaultRaceEvents
      class << self
        def publish_race_started(team_count, roles, max_ticks)
          EventBus.publish('vault_race.race_started', {
            team_count: team_count, roles: roles.map(&:to_s), max_ticks: max_ticks
          })
        end

        def publish_tick_started(tick, phase)
          EventBus.publish('vault_race.tick_started', { tick: tick, phase: phase.to_s })
        end

        def publish_agent_action(team_id, agent_id, action, tick)
          EventBus.publish('vault_race.agent_action', {
            team_id: team_id, agent_id: agent_id,
            action_type: action.type.to_s, target: action.target, tick: tick
          })
        end

        def publish_clue_found(team_id, agent_id, clue_id, tick)
          EventBus.publish('vault_race.clue_found', {
            team_id: team_id, agent_id: agent_id, clue_id: clue_id, tick: tick
          })
        end

        def publish_clue_shared(team_id, agent_id, clue_id, tick)
          EventBus.publish('vault_race.clue_shared', {
            team_id: team_id, agent_id: agent_id, clue_id: clue_id, tick: tick
          })
        end

        def publish_puzzle_solved(team_id, puzzle_id, agent_id, tick)
          EventBus.publish('vault_race.puzzle_solved', {
            team_id: team_id, puzzle_id: puzzle_id, solved_by: agent_id, tick: tick
          })
        end

        def publish_puzzle_failed(team_id, puzzle_id, agent_id, tick)
          EventBus.publish('vault_race.puzzle_failed', {
            team_id: team_id, puzzle_id: puzzle_id, attempted_by: agent_id, tick: tick
          })
        end

        def publish_hint_used(team_id, puzzle_id, tier, tick)
          EventBus.publish('vault_race.hint_used', {
            team_id: team_id, puzzle_id: puzzle_id, tier: tier, tick: tick
          })
        end

        def publish_rival_signal(team_id, direction, gap, tick)
          EventBus.publish('vault_race.rival_signal', {
            team_id: team_id, direction: direction.to_s, gap: gap.to_s, tick: tick
          })
        end

        def publish_phase_changed(team_id, old_phase, new_phase, tick)
          EventBus.publish('vault_race.phase_changed', {
            team_id: team_id, old_phase: old_phase.to_s, new_phase: new_phase.to_s, tick: tick
          })
        end

        def publish_race_completed(winner, ticks, summaries)
          EventBus.publish('vault_race.race_completed', {
            winner: winner, ticks: ticks, summaries: summaries
          })
        end

        def publish_items_combined(team_id, agent_id, item_a, item_b, result, tick)
          EventBus.publish('vault_race.items_combined', {
            team_id: team_id, agent_id: agent_id,
            items: [item_a, item_b], produced: result, tick: tick
          })
        end
      end
    end
  end
end
