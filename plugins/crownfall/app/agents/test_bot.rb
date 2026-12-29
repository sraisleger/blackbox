module Blackbox
  module Crownfall
    class TestBot < RTSAgent
      def initialize(id:, name:, seat:, faction_id:, profile_name: 'test_bot')
        super(
          id: id, name: name, seat: seat,
          faction_id: faction_id,
          profile: nil, provider: nil,
          profile_name: profile_name
        )
      end

      def decide(game_state)
        case game_state.phase
        when :diplomacy
          diplomacy_decide(game_state)
        when :command
          command_decide(game_state)
        when :review, :resolution
          [Action.hold]
        else
          [Action.hold]
        end
      end

      private

      def diplomacy_decide(game_state)
        actions = []

        if game_state.diplomatic_channels && game_state.diplomatic_channels[:pending]&.any?
          pending = game_state.diplomatic_channels[:pending].first
          actions << Action.accept_delegate(pending[:sender_id])
        elsif rand < 0.3
          rivals = game_state.visible_factions || []
          target = rivals.sample
          if target && game_state.diplomatic_channels
            slots_used = game_state.diplomatic_channels[:slots_used] || 0
            slots_total = game_state.diplomatic_channels[:slots_total] || 5
            if slots_used < slots_total
              actions << Action.send_delegate(target[:id])
            end
          end
        end

        actions.empty? ? [Action.hold] : actions
      end

      def command_decide(game_state)
        actions = []

        if rand < 0.4 && @territories.any?
          target = random_adjacent_enemy_territory(game_state)
          if target
            units_available = @territories.sum(&:total_units)
            attack_count = [units_available / 2, 15].min
            attack_count = [attack_count, 5].max
            if attack_count > 0
              follow_up = nil
              if rand < 0.3
                fu_target = random_adjacent_enemy_territory(game_state, target)
                follow_up = Action.attack(fu_target, attack_count / 2) if fu_target
              end
              actions << Action.attack(target, attack_count, follow_up: follow_up)
            end
          end
        end

        if rand < 0.5 && @treasury && @treasury > 100
          build_count = rand(3..8)
          actions << Action.build(build_count)
        end

        if rand < 0.2 && @treasury && @treasury > 200
          actions << Action.invest_tech(rand(50..150))
        end

        if rand < 0.15 && @territories.any? && @treasury && @treasury > 60
          fort_target = @territories.sample
          actions << Action.fortify(fort_target.id, 1) if fort_target
        end

        actions.empty? ? [Action.hold] : actions
      end

      def random_adjacent_enemy_territory(game_state, exclude_id = nil)
        map = game_state.map
        return nil unless map

        my_territory_ids = @territories.map(&:id)
        adjacent_enemy_ids = []

        my_territory_ids.each do |my_id|
          map.neighbors_of(my_id).each do |neighbor_id|
            neighbor = map.territories[neighbor_id.to_s] || map.territories[neighbor_id]
            next unless neighbor
            next if neighbor.owner_id == @faction_id
            next if neighbor.id == exclude_id
            adjacent_enemy_ids << neighbor.id
          end
        end

        adjacent_enemy_ids.uniq.sample
      end
    end
  end
end
