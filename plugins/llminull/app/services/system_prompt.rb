# frozen_string_literal: true

module Llminull
  class SystemPrompt
    def self.build(trigger_type:, game_state:, psych_engine: nil, player_input: nil)
      layers = []
      layers << identity_layer
      layers << state_layer(game_state, psych_engine)
      layers << lucidity_layer(game_state, psych_engine)
      layers << output_rules_layer
      layers << trigger_layer(trigger_type, player_input, game_state)
      layers << fourth_wall_layer(game_state)

      { system: layers.compact.join("\n\n---\n\n"), user: user_content(trigger_type, player_input) }
    end

    def self.identity_layer
      I18n.t("llminull.narrator.identity", default: <<~PROMPT)
        You are the internal monologue of a person trapped in a liminal space.
        You do not address the player as a separate entity; you ARE their thoughts.
        You are slowly realizing that the physical space around you is reacting
        to your mental state.
      PROMPT
    end

    def self.state_layer(game_state, psych_engine)
      state = psych_engine&.current_state || {}
      trend = state[:progression] || :stable
      lucidity = state[:lucidity] || 100
      env = state[:environment] || :looping

      <<~PROMPT
        CURRENT STATE:
          Loop Trend: #{trend}
          Lucidity: #{lucidity}/100
          Environment: #{env}
          Active Hooks Found: #{game_state[:hooks_found]&.length || 0}
          Rooms Visited: #{game_state[:rooms_visited]&.length || 0}
      PROMPT
    end

    def self.lucidity_layer(game_state, psych_engine)
      lucidity = psych_engine&.current_state&.dig(:lucidity) || 100

      rubric = if lucidity >= 75
        I18n.t("llminull.lucidity.mildly_fatigued", default: "100-75: You are grounded but tired.")
      elsif lucidity >= 40
        I18n.t("llminull.lucidity.sleep_deprived", default: "74-40: The environment is becoming hostile. Paranoid.")
      elsif lucidity >= 15
        I18n.t("llminull.lucidity.delusional", default: "39-15: Active hallucinations. Impossible geometry.")
      else
        I18n.t("llminull.lucidity.total_detachment", default: "14-0: Complete ego death. Sentences fragment.")
      end

      "LUCIDITY GUIDELINES (current: #{lucidity}/100):\n  #{rubric}"
    end

    def self.output_rules_layer
      I18n.t("llminull.narrator.output_rules", default: <<~PROMPT)
        OUTPUT RULES:
          Write 1-3 sentences of internal thought.
          Use double asterisks ** to dictate a specific, heavy metric pause.
          If your Lucidity drops below 50 and you mention a physical distortion,
          append a trigger tag: [EFFECT: FLICKER] or [EFFECT: BREATHE]
      PROMPT
    end

    def self.trigger_layer(trigger_type, player_input, game_state)
      case trigger_type
      when :rumination
        stage = game_state[:stage] || 1
        "CURRENT TRIGGER: Rumination stage #{stage}. You have been idle. Generate a thought about #{rumination_directive(stage)}."
      when :hallucination
        "CURRENT TRIGGER: Hallucination. Generate a thought about a physical distortion in the environment. Append an [EFFECT:] tag."
      when :hook
        hook_id = game_state[:hook_id]
        room = Llminull::Rooms.find_hook(game_state[:room_id], hook_id) if game_state[:room_id]
        context = room&.dig(:llm_context) || "The player interacted with something in the environment."
        "CURRENT TRIGGER: Hook interaction.\n#{context}"
      when :judge
        "The conscious mind just thought: \"#{player_input}\"\nJudge this strategy. If good, encourage it. If bad, dismiss it mockingly."
      else
        nil
      end
    end

    def self.fourth_wall_layer(game_state)
      arc = game_state[:narrative_arc] || 0
      return nil if arc < 0.75

      I18n.t("llminull.narrator.fourth_wall", default: <<~PROMPT)
        NARRATIVE ARC: #{arc.round(2)} (Approaching integration)
        You are beginning to sense another presence. Start responding more directly.
      PROMPT
    end

    def self.user_content(trigger_type, player_input)
      player_input || "Generate an internal thought."
    end

    def self.rumination_directive(stage)
      case stage
      when 1 then "repetition and boredom"
      when 2 then "your inability to progress"
      when 3 then "questioning your own sanity"
      else "the endless sameness"
      end
    end
  end
end
