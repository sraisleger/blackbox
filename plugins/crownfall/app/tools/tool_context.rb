module Blackbox
  module Crownfall
    module Tool
      module Context
        def current_game
          Blackbox::Crownfall::Tool.current_game
        end

        def current_map
          Blackbox::Crownfall::Tool.current_map
        end

        def current_supply
          Blackbox::Crownfall::Tool.current_supply
        end

        def current_faction_id
          Blackbox::Crownfall::Tool.current_faction_id
        end
      end

      class << self
        attr_accessor :current_game, :current_map, :current_supply, :current_faction_id

        def with_context(game, map, supply, faction_id)
          prev = [@current_game, @current_map, @current_supply, @current_faction_id]
          @current_game = game
          @current_map = map
          @current_supply = supply
          @current_faction_id = faction_id
          yield
        ensure
          @current_game, @current_map, @current_supply, @current_faction_id = prev
        end

        def register_all!
          Blackbox::Tool::Registry.register(EvaluateBoardState)
          Blackbox::Tool::Registry.register(CalculateAttackOdds)
          Blackbox::Tool::Registry.register(GetTerritoryInfo)
          Blackbox::Tool::Registry.register(GetSupplyInfo)
          Blackbox::Tool::Registry.register(GetDiplomacyStatus)
          Blackbox::Tool::Registry.register(GetThreatAssessment)
          extend_all_tools!
        end

        def extend_all_tools!
          constants.each do |c|
            const = const_get(c)
            next unless const.is_a?(Class) && const < Blackbox::Tool::BaseTool
            const.extend(Context) unless const.singleton_class.ancestors.include?(Context)
          end
        end
      end
    end
  end
end
