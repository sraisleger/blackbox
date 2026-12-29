# frozen_string_literal: true

module Blackbox
  module PluginSystem
    # Base concern for plugin configurator models (ActiveModel-backed).
    # Replaces AR-backed models with a JSONB-backed configuration object
    # that responds to the same protocol interface.
    #
    # Usage in a plugin model:
    #   class Interactions::PokerGame
    #     include Blackbox::PluginSystem::Configurator
    #     include InteractionPlugin
    #
    #     attribute :max_players, :integer, default: 6
    #     attribute :starting_stack, :integer, default: 1000
    #   end
    module Configurator
      extend ActiveSupport::Concern

      included do
        include ActiveModel::Model
        include ActiveModel::Attributes
        include ActiveModel::Validations
        include ActiveModel::Validations::Callbacks
      end

      def to_configuration
        attributes.compact
      end

      def new_record?
        true
      end
    end
  end
end
