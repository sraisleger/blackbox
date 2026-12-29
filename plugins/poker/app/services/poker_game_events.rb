module Blackbox
  module Poker
    module GameEvents
      class << self
        def publish_hand_started(hand_number, dealer_seat, blinds, players)
          EventBus.publish('poker.hand_started', {
            hand_number: hand_number,
            dealer_seat: dealer_seat,
            small_blind: blinds[:sb],
            big_blind: blinds[:bb],
            players: players.map { |p| { id: p.id, name: p.name, seat: p.seat, stack: p.stack } }
          })
        end

        def publish_hole_cards_dealt(hand_number, player_id, cards)
          EventBus.publish('poker.hole_cards_dealt', {
            hand_number: hand_number,
            player_id: player_id,
            cards: cards.map(&:to_s)
          })
        end

        def publish_street_started(hand_number, street, board, pot)
          EventBus.publish('poker.street_started', {
            hand_number: hand_number,
            street: street.to_s,
            board: board.map(&:to_s),
            pot: pot
          })
        end

        def publish_action(hand_number, street, player_id, action)
          EventBus.publish('poker.action', {
            hand_number: hand_number,
            street: street.to_s,
            player_id: player_id,
            action_type: action.type.to_s,
            amount: action.amount
          })
        end

        def publish_action_invalid(hand_number, street, player_id, action, errors)
          EventBus.publish('poker.action_invalid', {
            hand_number: hand_number,
            street: street.to_s,
            player_id: player_id,
            attempted_action: action.type.to_s,
            attempted_amount: action.amount,
            errors: errors
          })
        end

        def publish_showdown(hand_number, results)
          EventBus.publish('poker.showdown', {
            hand_number: hand_number,
            results: results.map do |r|
              {
                player_id: r[:player_id],
                hand_rank: r[:hand]&.rank_name&.to_s,
                best_five: r[:hand]&.best_five&.map(&:to_s),
                score: r[:hand]&.score
              }
            end
          })
        end

        def publish_pot_awarded(hand_number, winners)
          EventBus.publish('poker.pot_awarded', {
            hand_number: hand_number,
            winners: winners.map do |w|
              { player_id: w[:player_id], amount: w[:amount] }
            end
          })
        end

        def publish_hand_completed(hand_number, final_stacks)
          EventBus.publish('poker.hand_completed', {
            hand_number: hand_number,
            final_stacks: final_stacks
          })
        end

        def publish_player_eliminated(player_id, hand_number)
          EventBus.publish('poker.player_eliminated', {
            player_id: player_id,
            hand_number: hand_number
          })
        end

        def publish_game_started(mode, num_players, starting_stack, blinds)
          EventBus.publish('poker.game_started', {
            mode: mode.to_s,
            num_players: num_players,
            starting_stack: starting_stack,
            small_blind: blinds[:sb],
            big_blind: blinds[:bb]
          })
        end

        def publish_game_completed(final_results)
          EventBus.publish('poker.game_completed', {
            final_results: final_results
          })
        end

        def publish_blinds_increased(level, sb, bb, hand_number)
          EventBus.publish('poker.blinds_increased', {
            level: level,
            small_blind: sb,
            big_blind: bb,
            hand_number: hand_number
          })
        end

        def publish_heads_up_started(hand_number)
          EventBus.publish('poker.heads_up_started', {
            hand_number: hand_number
          })
        end
      end
    end
  end
end
