require_relative 'action'

module Blackbox
  module Poker
    class ActionParser
      PARSE_ERROR = "Could not parse action from LLM response"

      def self.parse(response_text)
        return Action.fold if response_text.nil? || response_text.strip.empty?

        action_line = extract_action_line(response_text)
        return Action.fold if action_line.nil?

        parse_action_line(action_line)
      end

      def self.extract_action_line(text)
        lines = text.strip.split("\n")
        lines.reverse.find { |l| l.match?(/ACTION:\s*/i) }
      end

      def self.parse_action_line(line)
        match = line.match(/ACTION:\s*(\w+)\s*(\d+)?/i)
        return Action.fold unless match

        action_type = match[1].downcase.to_sym
        amount = match[2] ? match[2].to_i : 0

        case action_type
        when :fold then Action.fold
        when :check then Action.check
        when :call then Action.call(amount)
        when :raise then Action.raise_to(amount)
        when :bet then Action.bet(amount)
        else Action.fold
        end
      end
    end
  end
end
