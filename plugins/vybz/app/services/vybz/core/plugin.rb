module Vybz
  module Core
    class Plugin
      attr_reader :name

      def initialize(name:)
        @name = name
      end
    end
  end
end
