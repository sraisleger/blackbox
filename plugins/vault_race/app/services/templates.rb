module Blackbox
  module VaultRace
    module Templates
      PHASE_INTROS = {
        exploration: "You are in the exploration phase. Focus on discovering rooms, inspecting objects, and finding clues. Share what you find with your team.",
        deduction: "You are in the deduction phase. Clues and items should be coming together. Work on combining items and attempting puzzles you're confident about.",
        time_pressure: "You are in the time pressure phase. The clock is ticking. Take calculated risks — verify quickly and attempt before time runs out.",
        endgame: "You are in the endgame. Every second counts. Don't second-guess — make your best attempt and commit."
      }.freeze

      def self.phase_intro(phase)
        PHASE_INTROS[phase] || PHASE_INTROS[:exploration]
      end

      def self.rival_signal_text(direction, gap)
        case direction
        when :ahead
          "Your team is ahead of the rival (gap: #{gap}). You have time to verify before committing."
        when :behind
          "Your team is behind the rival (gap: #{gap}). Consider taking calculated risks — time matters."
        else
          "Your team is even with the rival. Keep up the pace."
        end
      end
    end
  end
end
