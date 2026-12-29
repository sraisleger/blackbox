module Blackbox
  module Crownfall
    class PopulationManager
      attr_reader :map, :factions, :action_history

      def initialize(map, factions, action_history = [])
        @map = map
        @factions = factions
        @action_history = action_history
      end

      def process_round!(round_number)
        @map.territories.values.each do |territory|
          next unless territory.owner_id
          process_border_influence!(territory)
          process_economic_effects!(territory)
          process_overextension!(territory)
          process_fortification_bonus!(territory)
          process_desertion!(territory, round_number)
          process_revolt!(territory, round_number)
        end
        process_cascading_influence!
      end

      def init_allegiance_for_territory(territory, owner_id)
        territory.set_allegiance(owner_id, 1.0)
        @factions.each do |f|
          next if f.id == owner_id
          territory.set_allegiance(f.id, 0.0)
        end
      end

      def record_betrayal!(betrayer_id, betrayed_id)
        @map.territories.values.each do |t|
          if t.owner_id == betrayed_id
            t.set_allegiance(betrayer_id, 0.0)
          end
        end
        @map.territories.values.each do |t|
          next if t.owner_id == betrayer_id
          t.adjust_allegiance(betrayer_id, -0.1)
        end
        Blackbox::EventBus.publish('crownfall.allegiance_shift', {
          type: :betrayal, betrayer: betrayer_id, betrayed: betrayed_id
        })
      end

      def record_capital_capture!(territory, capturer_id)
        territory.adjust_allegiance(capturer_id, -0.3)
        Blackbox::EventBus.publish('crownfall.allegiance_shift', {
          type: :capital_capture, territory: territory.id, capturer: capturer_id
        })
      end

      def record_absorption!(absorbed_faction_id, absorber_id)
        @map.territories.values.each do |t|
          next unless t.owner_id == absorber_id
          was_absorbed = t.allegiance[absorbed_faction_id] && t.allegiance[absorbed_faction_id] > 0
          if was_absorbed || t.allegiance[absorber_id] && t.allegiance[absorber_id] < 0.5
            t.adjust_allegiance(absorber_id, 0.07)
          end
        end
      end

      def allegiance_summary(territory, viewer_faction_id = nil)
        return { score: 1.0, label: :loyal } unless territory.owner_id
        score = territory.allegiance_to(territory.owner_id)
        label = if score >= 0.8 then :loyal
        elsif score >= 0.5 then :content
        elsif score >= 0.3 then :restless
        else :rebellious
        end
        { score: score, label: label }
      end

      private

      def process_border_influence!(territory)
        return unless territory.owner_id
        @map.neighbors_of(territory.id).each do |nid|
          neighbor = @map.territories[nid.to_s] || @map.territories[nid]
          next unless neighbor && neighbor.owner_id && neighbor.owner_id != territory.owner_id
          territory.adjust_allegiance(neighbor.owner_id, 0.02)
        end
      end

      def process_cascading_influence!
        @map.territories.values.each do |border_t|
          next unless border_t.owner_id
          @map.neighbors_of(border_t.id).each do |nid|
            inner = @map.territories[nid.to_s] || @map.territories[nid]
            next unless inner && inner.owner_id == border_t.owner_id

            is_border = @map.neighbors_of(inner.id).any? do |inner_nid|
              nt = @map.territories[inner_nid.to_s] || @map.territories[inner_nid]
              nt && nt.owner_id && nt.owner_id != inner.owner_id
            end
            next if is_border

            @map.neighbors_of(border_t.id).each do |border_nid|
              bn = @map.territories[border_nid.to_s] || @map.territories[border_nid]
              next unless bn && bn.owner_id && bn.owner_id != border_t.owner_id
              inner.adjust_allegiance(bn.owner_id, 0.01)
            end
          end
        end
      end

      def process_economic_effects!(territory)
        return unless territory.owner_id
        faction = @factions.find { |f| f.id == territory.owner_id }
        return unless faction

        if faction.treasury && faction.treasury > 500
          territory.adjust_allegiance(territory.owner_id, 0.01)
        elsif faction.treasury && faction.treasury < 0
          territory.adjust_allegiance(territory.owner_id, -0.05)
        end
      end

      def process_overextension!(territory)
        return unless territory.owner_id
        faction = @factions.find { |f| f.id == territory.owner_id }
        return unless faction
        return unless faction.territories.size > 15
        return if territory.is_capital

        territory.adjust_allegiance(territory.owner_id, -0.02)
      end

      def process_fortification_bonus!(territory)
        return unless territory.owner_id
        return if territory.fortification_level.nil? || territory.fortification_level == 0
        territory.adjust_allegiance(territory.owner_id, 0.01)
      end

      def process_desertion!(territory, round_number)
        return unless territory.owner_id
        score = territory.allegiance_to(territory.owner_id)
        return if score >= 0.5

        desertion_rate = score < 0.3 ? 0.15 : 0.05
        total = territory.total_units
        return if total <= 0

        deserters = (total * desertion_rate).round
        return if deserters <= 0

        if territory.units.is_a?(Hash)
          territory.units.each do |type, count|
            lost = (count * desertion_rate).round
            territory.remove_units(type, lost) if lost > 0
          end
        else
          territory.units = [territory.units - deserters, 0].max
        end

        Blackbox::EventBus.publish('crownfall.desertion', {
          territory_id: territory.id, deserters: deserters, round: round_number
        })
      end

      def process_revolt!(territory, round_number)
        return unless territory.owner_id
        score = territory.allegiance_to(territory.owner_id)
        return if score >= 0.2

        best_neighbor = nil
        best_score = 0.5

        @map.neighbors_of(territory.id).each do |nid|
          neighbor = @map.territories[nid.to_s] || @map.territories[nid]
          next unless neighbor && neighbor.owner_id && neighbor.owner_id != territory.owner_id
          n_score = territory.allegiance_to(neighbor.owner_id)
          if n_score > best_score
            best_score = n_score
            best_neighbor = neighbor.owner_id
          end
        end

        return unless best_neighbor

        if rand < 0.10
          old_owner = territory.owner_id
          territory.owner_id = best_neighbor
          territory.fortification_level = 0

          old_faction = @factions.find { |f| f.id == old_owner }
          new_faction = @factions.find { |f| f.id == best_neighbor }

          if old_faction && new_faction
            old_faction.territories.delete(territory)
            new_faction.territories << territory
          end

          Blackbox::EventBus.publish('crownfall.revolt', {
            territory_id: territory.id, from: old_owner, to: best_neighbor,
            round: round_number
          })
        end
      end
    end
  end
end
