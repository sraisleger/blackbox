module Blackbox
  module VaultRace
    class Race
      attr_reader :teams, :tick, :winner, :wired_engine

      def initialize(floor_plan:, roles_per_team: %i[solver scout communicator],
                     provider: nil, wired: true, max_ticks: 500)
        @floor_plan = floor_plan
        @provider = provider
        @roles_per_team = roles_per_team
        @max_ticks = max_ticks
        @tick = 0
        @winner = nil
        @use_wired = wired

        setup_workspaces
        setup_wired if @use_wired
        Tool.register_all! if defined?(Tool)
        create_teams
      end

      def run!
        VaultRaceEvents.publish_race_started(@teams.size, @roles_per_team, @max_ticks)

        until @winner || @tick >= @max_ticks
          @tick += 1
          current_phase = phase_for_tick(@tick)
          VaultRaceEvents.publish_tick_started(@tick, current_phase)

          @teams.each_value { |team| step_team!(team, current_phase) }
          broadcast_rival_pressure!
          check_winner!
        end

        results = final_results
        VaultRaceEvents.publish_race_completed(@winner, @tick, results[:summaries])
        results
      end

      private

      def step_team!(team, phase)
        team[:engine].tick!
        team[:agents].each do |escape_agent|
          room_state = build_room_state(team, escape_agent, phase)
          actions = escape_agent.decide(room_state)
          actions.each do |action|
            VaultRaceEvents.publish_agent_action(team[:id], escape_agent.id, action, @tick)
            ActionRouter.apply!(team[:engine], escape_agent, action)
          end
        end
        @wired_engine&.run_reflection!(team[:agents]) if @wired_engine
      end

      def check_winner!
        @teams.each do |team_id, team|
          if team[:engine].lock_state.solved?(:final_vault_door)
            @winner ||= team_id
            break
          end
        end
      end

      def broadcast_rival_pressure!
        a_progress = @teams[:team_a][:engine].lock_state.solved_count
        b_progress = @teams[:team_b][:engine].lock_state.solved_count
        gap = (a_progress - b_progress).abs

        a_dir = a_progress > b_progress ? :ahead : (a_progress < b_progress ? :behind : :even)
        b_dir = b_progress > a_progress ? :ahead : (b_progress < a_progress ? :behind : :even)

        @teams[:team_a][:engine].set_rival_signal(a_dir, bucket(gap))
        @teams[:team_b][:engine].set_rival_signal(b_dir, bucket(gap))

        VaultRaceEvents.publish_rival_signal(:team_a, a_dir, bucket(gap), @tick)
        VaultRaceEvents.publish_rival_signal(:team_b, b_dir, bucket(gap), @tick)
      end

      def bucket(gap) = gap >= 3 ? :large : (gap.zero? ? :unknown : :small)

      def phase_for_tick(tick)
        return :exploration if tick <= 60
        return :deduction if tick <= 140
        return :time_pressure if tick <= 200
        :endgame
      end

      def setup_workspaces
        @workspace_a = Blackbox::Workspace.new(box_name: "vault_team_a", wired: @use_wired)
        @workspace_b = Blackbox::Workspace.new(box_name: "vault_team_b", wired: @use_wired)
      end

      def setup_wired
        Blackbox::Wired.activate!(boot: true)

        @wired_engine = VaultWiredEngine.new
        @wired_engine.activate!(load_i18n: true)

        Blackbox::Wired::RepresentationIntegration::I18nIntegration.load_locations!(
          base_path: File.expand_path('../../../config/locales', __dir__)
        )
      end

      def create_teams
        @teams = {
          team_a: build_team(:team_a, @roles_per_team),
          team_b: build_team(:team_b, @roles_per_team)
        }
        @wired_engine&.start_race!(@teams.size)
        @teams.each_value do |team|
          team[:agents].each { |agent| @wired_engine&.register_agent(agent) }
        end
      end

      def build_team(team_id, roles)
        engine = RoomEngine.new(team_id, @floor_plan)
        agents = roles.each_with_index.map do |role, i|
          if @provider.nil?
            TestBot.new(
              id: "#{role}_#{team_id}_#{i}",
              name: "#{role}_#{team_id}_#{i}",
              role: role,
              team_id: team_id,
              current_room_id: @floor_plan.starting_room_id
            )
          else
            profile_mod = Profiles[role]
            AgentFactory.create(
              team_id: team_id, agent_index: i, role: role,
              profile: profile_mod, provider: @provider,
              wired_engine: @wired_engine,
              starting_room: @floor_plan.starting_room_id
            )
          end
        end
        agents.each { |a| engine.set_agent_position!(a.id, @floor_plan.starting_room_id) }
        { id: team_id, engine: engine, agents: agents }
      end

      def build_room_state(team, agent, phase)
        engine = team[:engine]
        current_room = engine.room(agent.current_room_id)
        teammates_in_room = engine.agents_in_room(agent.current_room_id)
          .reject { |id| id == agent.id }
          .map { |id| id.to_s }
        active_puzzles = engine.active_puzzles_in(agent.current_room_id)

        RoomState.new(
          tick: @tick,
          phase: phase,
          current_room: current_room,
          teammates_in_room: teammates_in_room,
          team_inventory: engine.inventory,
          known_clues: engine.known_clues_for_team,
          discovered_clues: engine.discovered_clue_ids.map { |id| engine.clue(id) }.compact,
          active_puzzles: active_puzzles,
          your_role: agent.role,
          hints_available: engine.hints_available,
          team_log: engine.team_log,
          rival_pressure: engine.rival_signal,
          lock_state: engine.lock_state
        )
      end

      def final_results
        {
          winner: @winner,
          ticks: @tick,
          summaries: {
            team_a: @teams[:team_a][:engine].summary,
            team_b: @teams[:team_b][:engine].summary
          }
        }
      end
    end
  end
end
