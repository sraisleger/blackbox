module Blackbox
  module Poker
    module WiredIntegration
      class PokerInteractionHierarchy
        attr_reader :ecosystem_interaction, :temporal_interactions

        def initialize(wired_workspace)
          @wired_workspace = wired_workspace
          @temporal_interactions = {}
          @ecosystem_interaction = nil
        end

        def start_game!(num_players: 6)
          @ecosystem_interaction = ::Wired::Interactions::EcosystemInteraction.new(
            'poker_game',
            @wired_workspace,
            [],
            config: { num_players: num_players }
          )
          @ecosystem_interaction.register_with_workspace
          Blackbox::EventBus.publish('poker.wired.game_interaction_started', {
            interaction_id: @ecosystem_interaction.interaction_id
          })
          @ecosystem_interaction
        end

        def start_hand!(hand_number, participants)
          temporal = ::Wired::Interactions::TemporalInteraction.new(
            "hand_#{hand_number}",
            @wired_workspace,
            participants,
            checkpoints: [:preflop, :flop, :turn, :river, :showdown]
          )
          temporal.register_with_workspace
          @temporal_interactions[hand_number] = temporal

          Blackbox::EventBus.publish('poker.wired.hand_interaction_started', {
            hand_number: hand_number,
            interaction_id: temporal.interaction_id
          })

          temporal
        end

        def advance_to_checkpoint!(hand_number, street)
          temporal = @temporal_interactions[hand_number]
          return unless temporal

          Blackbox::EventBus.publish('poker.wired.checkpoint_advanced', {
            hand_number: hand_number,
            street: street,
            interaction_id: temporal.interaction_id
          })
        end

        def end_hand!(hand_number)
          temporal = @temporal_interactions.delete(hand_number)
          return unless temporal

          Blackbox::EventBus.publish('poker.wired.hand_interaction_ended', {
            hand_number: hand_number,
            interaction_id: temporal.interaction_id
          })
        end

        def end_game!
          @temporal_interactions.clear

          if @ecosystem_interaction
            Blackbox::EventBus.publish('poker.wired.game_interaction_ended', {
              interaction_id: @ecosystem_interaction.interaction_id
            })
          end

          @ecosystem_interaction = nil
        end

        def current_hand_interaction(hand_number)
          @temporal_interactions[hand_number]
        end
      end
    end
  end
end
