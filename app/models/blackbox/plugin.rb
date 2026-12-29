# frozen_string_literal: true

module Blackbox
  class Plugin < Blackbox::ApplicationRecord
    self.table_name = "plugins"

    validates :identifier, presence: true, uniqueness: true

    # Convenience accessors that read from the metadata JSON column
    def plugin_name
      metadata["name"] if metadata
    end

    def plugin_version
      metadata["version"] if metadata
    end

    def plugin_author
      metadata["author"] if metadata
    end

    def plugin_description
      metadata["description"] if metadata
    end

    def plugin_icon
      metadata["icon"] if metadata
    end

    def plugin_category
      metadata["category"] if metadata
    end

    # Returns the in-memory Definition from the registry
    def definition
      Blackbox::PluginSystem.registry.find(identifier)
    end
  end
end
