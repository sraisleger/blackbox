module Blackbox
  module Poker
    module Tool
      class GetPositionInfo < Blackbox::Tool::BaseTool
        name "poker_get_position_info"
        description "Get your positional awareness at the table — position name, " \
                    "who acts after you, and positional advantage rating."

        parameter :seat, type: :integer, required: true,
          description: "Your seat number (0-indexed)"
        parameter :dealer_seat, type: :integer, required: true,
          description: "Dealer button seat number"
        parameter :num_players, type: :integer, required: true,
          description: "Number of active players at the table"

        def self.execute(seat:, dealer_seat:, num_players:, **)
          position = calculate_position(seat, dealer_seat, num_players)
          acts_after = calculate_acts_after(seat, dealer_seat, num_players)
          advantage = positional_advantage(position)

          {
            position: position,
            position_name: position_name(position),
            acts_after_you: acts_after,
            positional_advantage: advantage,
            description: describe_position(position, acts_after)
          }
        end

        private

        def self.calculate_position(seat, dealer_seat, num)
          return :bb if num == 2
          offset = (seat - dealer_seat) % num
          case offset
          when 1 then :sb
          when 2 then :bb
          when 3 then :utg
          when 4 then :mp
          when 5 then :co
          when 0 then :btn
          else :utg
          end
        end

        def self.position_name(pos)
          { sb: "Small Blind", bb: "Big Blind", utg: "Under the Gun",
            mp: "Middle Position", co: "Cut Off", btn: "Button" }[pos] || pos.to_s.upcase
        end

        def self.calculate_acts_after(seat, dealer_seat, num)
          acts = []
          current = seat
          (num - 1).times do
            current = (current + 1) % num
            acts << current
          end
          acts
        end

        def self.positional_advantage(pos)
          case pos
          when :btn then 0.95
          when :co then 0.80
          when :mp then 0.55
          when :utg then 0.30
          when :sb then 0.20
          when :bb then 0.40
          else 0.50
          end
        end

        def self.describe_position(pos, acts_after)
          case pos
          when :btn
            "Button — best position. You act last postflop. #{acts_after.size} players act before you."
          when :co
            "Cut Off — strong position. You act near-last. #{acts_after.size} players act after you."
          when :mp
            "Middle Position — moderate position. #{acts_after.size} players act after you."
          when :utg
            "Under the Gun — worst position preflop. #{acts_after.size} players act after you."
          when :sb
            "Small Blind — worst position postflop, must act first. #{acts_after.size} players act after you."
          when :bb
            "Big Blind — last to act preflop, but first postflop. #{acts_after.size} players act after you."
          else
            "Position: #{pos}"
          end
        end
      end
    end
  end
end
