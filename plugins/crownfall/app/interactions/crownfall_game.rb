module Blackbox
  module Crownfall
    class CrownfallGame
      attr_reader :mode, :factions, :round_count, :era, :map, :supply_manager,
                  :workspace, :wired_engine, :action_history, :diplomacy_ledger,
                  :diplomatic_channels, :capital_hold_counters

      ERA_SCHEDULE = [
        { name: :bronze,  modifier: 1.0, duration: 15 },
        { name: :iron,    modifier: 1.3, duration: 15 },
        { name: :steel,   modifier: 1.6, duration: 20 }
      ].freeze

      def initialize(mode: :skirmish, num_factions: 6, starting_treasury: 500,
                     map_config: nil, provider: nil, wired: false)
        @mode = mode
        @num_factions = num_factions
        @starting_treasury = starting_treasury
        @provider = provider
        @factions = []
        @round_count = 0
        @era = :bronze
        @era_index = 0
        @game_over = false
        @max_rounds = nil
        @use_wired = wired
        @action_history = []
        @diplomacy_ledger = {}
        @diplomatic_channels = DiplomaticChannelManager.new
        @capital_hold_counters = {}

        setup_map(map_config)
        setup_supply_manager
        create_factions
        setup_wired if @use_wired
      end

      def play!(max_rounds: nil)
        @max_rounds = max_rounds
        GameEvents.publish_game_started(@mode, @num_factions, @starting_treasury)

        until @game_over || (@max_rounds && @round_count >= @max_rounds)
          play_round!
          advance_era_clock!
          check_game_over!
        end

        results = final_results
        GameEvents.publish_game_completed(results)
        results
      end

      def era_modifier
        ERA_SCHEDULE[@era_index][:modifier]
      end

      private

      def play_round!
        @round_count += 1
        GameEvents.publish_turn_started(@round_count, @era)

        engine = RoundEngine.new(self, @factions, @map, @supply_manager, @wired_engine)
        engine.execute!
      end

      def setup_map(map_config)
        @map = map_config || default_map
      end

      def setup_supply_manager
        @supply_manager = SupplyManager.new(
          starting_treasury: @starting_treasury,
          unit_cap_per_faction: 100
        )
      end

      def create_factions
        profiles = Profiles::ALL_PROFILES.take(@num_factions)
        profiles.each_with_index do |profile_mod, i|
          agent = if @provider
            AgentFactory.create(
              faction_index: i,
              treasury: @starting_treasury,
              profile: profile_mod,
              provider: @provider,
              wired_engine: @wired_engine,
              name: "#{profile_mod::NAME}_#{i}"
            )
          else
            TestBot.new(
              id: "#{profile_mod::NAME}_#{i}",
              name: "#{profile_mod::NAME}_#{i}",
              seat: i,
              faction_id: "#{profile_mod::NAME}_#{i}"
            )
          end

          assign_starting_territories(agent, i)
          @supply_manager.register_faction!(agent.id, starting_amount: @starting_treasury)
          agent.treasury = @starting_treasury
          @wired_engine&.register_agent(agent)
          @factions << agent
        end

        init_allegiance!
      end

      def assign_starting_territories(agent, faction_index)
        territories_per_faction = 4
        start = faction_index * territories_per_faction
        assigned = @map.territories.values[start, territories_per_faction]

        assigned.each do |t|
          t.owner_id = agent.id
          t.units = { ground: 10, air: 0, naval: 0, autonomous: 0 }
          t.fortification_level = 0
          t.production_points = 0
          agent.territories << t

          if t.is_capital
            agent.capital_territory_id = t.id
          end
        end

        unless assigned.any?(&:is_capital)
          capital = assigned.first
          capital.instance_variable_set(:@is_capital, true)
          capital.instance_variable_set(:@base_yield, (capital.base_yield * 1.5).to_i)
          agent.capital_territory_id = capital.id
        end
      end

      def init_allegiance!
        pop_manager = PopulationManager.new(@map, @factions, @action_history)
        @map.territories.values.each do |t|
          next unless t.owner_id
          pop_manager.init_allegiance_for_territory(t, t.owner_id)
        end
      end

      def setup_wired
        Blackbox::Wired.activate!(boot: true)
        @wired_engine = WiredIntegration::CrownfallWiredEngine.new
        @wired_engine.activate!(load_i18n: true)
      end

      def advance_era_clock!
        if @era_index < ERA_SCHEDULE.length - 1
          elapsed = ERA_SCHEDULE.take(@era_index + 1).sum { |e| e[:duration] }
          if @round_count >= elapsed
            @era_index += 1
            new_era = ERA_SCHEDULE[@era_index]
            @era = new_era[:name]
            GameEvents.publish_era_advanced(@era, new_era[:modifier])
          end
        end
      end

      def check_game_over!
        @factions.each do |f|
          if !f.eliminated && f.territories.empty?
            f.eliminated = true
            GameEvents.publish_faction_eliminated(f.id, @round_count)
          end
        end

        active = @factions.reject(&:eliminated)
        if @mode == :conquest
          @game_over = active.size <= 1
        else
          @game_over = @max_rounds && @round_count >= @max_rounds
        end
      end

      def final_results
        @factions.sort_by { |f| -f.territories.size }.map.with_index do |f, i|
          { rank: i + 1, name: f.name, profile: f.profile_name,
            territories_held: f.territories.size, treasury: f.treasury,
            tech_tier: @supply_manager.tech_tier_for(f.id),
            eliminated: f.eliminated,
            sub_commanders: f.sub_commanders&.map(&:id) || [] }
        end
      end

      def default_map
        territories = []
        regions = [:northlands, :eastmarch, :southvale, :westreach]
        terrain_cycle = [:plains, :mountains, :forest, :coastal, :plains, :desert]

        24.times do |i|
          region = regions[i / 6]
          is_capital = (i % 6 == 0)
          terrain = terrain_cycle[i % terrain_cycle.size]

          territories << Territory.new(
            id: "t#{i}",
            name: "Territory #{i}",
            region: region,
            base_yield: 10 + (i % 5),
            defensibility: 0.1 + (i % 4) * 0.1,
            is_capital: is_capital,
            population: 80 + (i * 7) % 120,
            terrain_type: terrain
          )
        end

        adjacency = {}
        24.times do |i|
          neighbors = []
          row = i / 6
          col = i % 6

          neighbors << "t#{i - 6}" if row > 0
          neighbors << "t#{i + 6}" if row < 3
          neighbors << "t#{i - 1}" if col > 0
          neighbors << "t#{i + 1}" if col < 5

          adjacency["t#{i}"] = neighbors
        end

        region_bonuses = {
          northlands: 15,
          eastmarch: 15,
          southvale: 15,
          westreach: 15
        }

        Map.new(territories: territories, adjacency: adjacency, region_bonuses: region_bonuses)
      end
    end
  end
end
