module Vybz
  module Techniques
    class Registry
      def initialize
        @techniques = {}
      end

      def register(char, technique)
        raise ArgumentError, "Character must be a single character" unless char.is_a?(String) && char.length == 1
        raise ArgumentError, "Technique must be a Vybz::Techniques::Base" unless technique.is_a?(Base)
        @techniques[char] = technique
      end

      def register_map(map)
        map.each do |char, technique|
          register(char, technique)
        end
      end

      def get(char)
        @techniques[char]
      end

      def clear
        @techniques.clear
      end

      class << self
        def instance
          @instance ||= new
        end

        def register(char, technique)
          instance.register(char, technique)
        end

        def register_map(map)
          instance.register_map(map)
        end

        def get(char)
          instance.get(char)
        end

        def clear
          instance.clear
        end
      end
    end
  end
end
