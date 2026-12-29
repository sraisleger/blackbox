module Llminull
  class ExplorationLoop
    attr_reader :game_state, :narrator, :psych_engine, :environment_state

    def initialize(provider: nil, wired: true)
      @provider = provider
      @use_wired = wired
      @game_state = GameState.new
      @environment_state = EnvironmentState.new
    end

    def play!
      GameEvents.publish_game_started
      setup_wired if @use_wired
      setup_narrator

      # The game loop is event-driven, not a tight while loop.
      # Player input (chat/clicks) and Wired clocks drive narration.
      # The loop waits for events via Blackbox::Session and EventBus.
      GameEvents.publish_awaiting_input
    end

    def handle_player_input(text)
      @psych_engine&.reset_rumination!
      result = @narrator.judge_strategy(text, player_context)
      update_progression(result)
      GameEvents.publish_awaiting_input
      result
    end

    def handle_hook_interaction(hook_id)
      @psych_engine&.reset_rumination!
      result = @narrator.generate_thought(:hook, hook_id: hook_id)
      @game_state.discover_hook(hook_id)
      update_progression(result)
      GameEvents.publish_awaiting_input
      result
    end

    def handle_rumination_trigger(stage)
      result = @narrator.generate_thought(:rumination, stage: stage)
      GameEvents.publish_awaiting_input
      result
    end

    def handle_hallucination_trigger
      result = @narrator.generate_thought(:hallucination)
      GameEvents.publish_awaiting_input
      result
    end

    private

    def setup_wired
      @psych_engine = Wired::PsychEngine.new
      @psych_engine.activate!(load_i18n: true)
    end

    def setup_narrator
      @narrator = Agent::Narrator.new(
        provider: @provider,
        psych_engine: @psych_engine
      )
      @psych_engine&.register_narrator(@narrator)
    end

    def player_context
      {
        current_hallway: @game_state.current_hallway,
        hooks_found: @game_state.hooks_found,
        rooms_visited: @game_state.rooms_visited
      }
    end

    def update_progression(result)
      # Good strategy → upward trend → pause lucidity decay / heal
      # Bad strategy → downward trend → resume decay
      if result[:positive]
        @psych_engine&.pause_lucidity_decay!
        @psych_engine&.heal_lucidity!(5.0)
      else
        @psych_engine&.dimensions&.dig(:progression)&.register_negative
      end
    end
  end
end
