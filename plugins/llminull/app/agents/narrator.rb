module Llminull
  module Agent
    class Narrator
      attr_reader :id, :name, :profile, :provider, :psych_engine
      attr_accessor :session_messages

      def initialize(id: "narrator", name: "Internal Monologue",
                     provider: nil, psych_engine: nil)
        @id = id
        @name = name
        @provider = provider || Blackbox::LLM::Provider.default
        @psych_engine = psych_engine
        @session_messages = []
      end

      def generate_thought(trigger_type, context = {})
        prompt = SystemPrompt.build(
          trigger_type: trigger_type,
          game_state: current_game_state(context),
          psych_engine: @psych_engine
        )

        response = process_with_llm(prompt)
        processed = HallucinationProcessor.process(response)
        publish_narration(processed[:text], processed[:effects])
        processed
      end

      def judge_strategy(player_input, context = {})
        prompt = SystemPrompt.build(
          trigger_type: :judge,
          player_input: player_input,
          game_state: current_game_state(context),
          psych_engine: @psych_engine
        )

        response = process_with_llm(prompt)
        processed = HallucinationProcessor.process(response)
        update_narrative_dimension(player_input, processed[:text])
        publish_narration(processed[:text], processed[:effects])
        processed
      end

      private

      def process_with_llm(prompt)
        messages = [
          { role: "system", content: prompt[:system] },
          { role: "user", content: prompt[:user] }
        ]
        response = @provider.chat(messages: messages)
        content = extract_content(response)
        @session_messages << { role: "assistant", content: content }
        content
      end

      def current_game_state(context = {})
        return context unless @psych_engine
        @psych_engine.current_state.merge(context)
      end

      def publish_narration(text, effects)
        GameEvents.publish_narration(text)
        effects.each { |e| GameEvents.publish_effect(e) }
      end

      def update_narrative_dimension(input, response)
        # Update NarrativeDimension based on judge outcome
        @psych_engine&.dimensions&.dig(:narrative)&.process_story_event(
          type: :strategy_judged,
          input: input,
          response: response
        )
      end

      def extract_content(response)
        return response if response.is_a?(String)
        return response.content if response.respond_to?(:content)
        return response[:content] if response.is_a?(Hash) && response[:content]
        response.to_s
      end
    end
  end
end
