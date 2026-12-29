require_relative '../services/poker_hand_engine'

module Blackbox
  module Poker
    class PokerGame
      attr_reader :mode, :players, :hand_count, :dealer_seat, :small_blind,
                  :big_blind, :starting_stack, :blind_schedule, :event_log,
                  :elimination_order, :current_blind_level, :heads_up_notified

      def initialize(mode: :cash, num_players: 6, starting_stack: 1000,
                     small_blind: 10, big_blind: 20,
                     agent_factory: nil, blind_schedule: nil,
                     event_log: true, wired_engine: nil)
        @mode = mode
        @num_players = num_players
        @starting_stack = starting_stack
        @small_blind = small_blind
        @big_blind = big_blind
        @blind_schedule = blind_schedule || default_tournament_schedule
        @players = []
        @hand_count = 0
        @dealer_seat = 0
        @game_over = false
        @current_blind_level = 0
        @event_log = []
        @agent_factory = agent_factory || default_factory
        @elimination_order = []
        @heads_up_notified = false
        @wired_engine = wired_engine

        setup_event_logging if event_log
        create_players
        assign_positions
      end

      def play!(max_hands: nil)
        GameEvents.publish_game_started(@mode, @num_players, @starting_stack, { sb: @small_blind, bb: @big_blind })

        until @game_over || (max_hands && @hand_count >= max_hands)
          play_hand!
          maybe_increase_blinds!
          rotate_button!
          check_heads_up!
          check_game_over!
        end

        results = final_results
        GameEvents.publish_game_completed(results)
        results
      end

      def play_hand!
        @hand_count += 1
        active = @players.select { |p| p.stack > 0 }
        return if active.size < 2

        dealer_seat = @dealer_seat
        unless active.any? { |p| p.seat == dealer_seat }
          dealer_seat = active.min_by { |p| (p.seat - @dealer_seat) % @players.size }.seat
        end

        engine = HandEngine.new(self, active, dealer_seat, @hand_count, @small_blind, @big_blind)
        engine.execute!

        if @mode == :tournament
          check_eliminations!
        end
      end

      def final_results
        ranked = @players.sort_by { |p| -p.stack }
        ranked.map.with_index do |p, i|
          { rank: i + 1, id: p.id, name: p.name, adapter_type: p.adapter_type,
            final_stack: p.stack, seat: p.seat,
            eliminated_at: @elimination_order.index(p.id)&.+(1),
            hands_survived: @elimination_order.include?(p.id) ? @elimination_order.index(p.id) : @hand_count }
        end
      end

      def game_over?
        @game_over
      end

      def heads_up?
        @players.count { |p| p.stack > 0 } == 2
      end

      def active_players
        @players.select { |p| p.stack > 0 }
      end

      private

      def default_factory
        ->(seat) {
          AgentAdapter::TestBot.new(
            id: "bot_#{seat}",
            name: "Bot #{seat + 1}",
            seat: seat,
            stack: @starting_stack,
            style: %i[fold_call raise_always random fold_call][seat % 4]
          )
        }
      end

      def default_tournament_schedule
        [
          { level: 1, sb: 10,  bb: 20,  hands: 20 },
          { level: 2, sb: 25,  bb: 50,  hands: 20 },
          { level: 3, sb: 50,  bb: 100, hands: 15 },
          { level: 4, sb: 100, bb: 200, hands: 10 },
          { level: 5, sb: 200, bb: 400, hands: 10 }
        ]
      end

      def create_players
        @num_players.times do |seat|
          @players << @agent_factory.call(seat)
        end
      end

      def assign_positions
        n = @players.size
        positions = case n
                    when 2 then %i[btn bb]
                    when 3..4 then %i[btn sb bb utg].first(n)
                    when 5..6 then %i[btn sb bb utg mp co].first(n)
                    else %i[btn sb bb utg utg1 mp mp1 co].first(n)
                    end

        @players.each_with_index do |player, i|
          player.position = positions[i]
        end
      end

      def rotate_button!
        loop do
          @dealer_seat = (@dealer_seat + 1) % @players.size
          break if @players[@dealer_seat].stack > 0
        end
      end

      def maybe_increase_blinds!
        return unless @mode == :tournament && @blind_schedule

        total = 0
        new_level = 0
        @blind_schedule.each_with_index do |entry, idx|
          break if @hand_count < total + entry[:hands]
          total += entry[:hands]
          new_level = idx + 1
        end

        if new_level > @current_blind_level && new_level < @blind_schedule.size
          entry = @blind_schedule[new_level]
          @current_blind_level = new_level
          @small_blind = entry[:sb]
          @big_blind = entry[:bb]
          GameEvents.publish_blinds_increased(entry[:level], @small_blind, @big_blind, @hand_count)
        elsif new_level >= @blind_schedule.size && @hand_count > 0
          hands_past_schedule = @hand_count - @blind_schedule.sum { |e| e[:hands] }
          interval = 10
          escalations = hands_past_schedule / interval
          if escalations > @current_blind_level - @blind_schedule.size + 1
            @current_blind_level = @blind_schedule.size + escalations
            @small_blind *= 2
            @big_blind *= 2
            GameEvents.publish_blinds_increased(@current_blind_level, @small_blind, @big_blind, @hand_count)
          end
        end
      end

      def check_eliminations!
        @eliminated ||= Set.new
        @players.each do |p|
          if p.stack <= 0 && !@eliminated.include?(p.id)
            @eliminated.add(p.id)
            @elimination_order << p.id
            GameEvents.publish_player_eliminated(p.id, @hand_count)
          end
        end
      end

      def check_heads_up!
        return if @heads_up_notified
        return unless @mode == :tournament
        return unless heads_up?

        @heads_up_notified = true
        GameEvents.publish_heads_up_started(@hand_count)
        assign_positions
      end

      def check_game_over!
        if @mode == :tournament
          active = @players.count { |p| p.stack > 0 }
          @game_over = active <= 1
        end
      end

      def setup_event_logging
        EventBus.subscribe('poker.*') do |event|
          @event_log << {
            event: event.name,
            data: event.data,
            timestamp: event.timestamp
          }
        end
      end
    end
  end
end
