# Blackbox::Components — Component registry and lazy-loading system
# Date: 2026-08-16
#
# This file sets up the component registry with autoload paths for each
# category. Components are NOT loaded at boot — they are discovered and
# loaded on demand via Blackbox::Components::Registry.load(category, name).
#
# To load components for a workspace:
#   Blackbox::Components::Registry.load_for_workspace(
#     tools: [:bash, :text_editor, :planning],
#     prompts: [:chain_of_thought, :react],
#     providers: [:ruby_llm, :open_router]
#   )
#
# To load all components in a category:
#   Blackbox::Components::Registry.load_category(:tools)

require_relative 'components/registry'

module Blackbox
  module Components
    class Error < Blackbox::Error; end

    class << self
      # Convenience accessor for the registry
      def registry
        Registry
      end

      # Setup autoload paths for all component categories.
      # Called once during engine initialization.
      def setup!
        return if @setup
        @setup = true

        # Register autoload paths — files are discovered but not loaded
        Registry.register_autoload_path(:tools, "blackbox/components/tools")
        Registry.register_autoload_path(:prompts, "blackbox/components/prompts")
        Registry.register_autoload_path(:providers, "blackbox/components/providers")
        Registry.register_autoload_path(:routers, "blackbox/components/routers")
        Registry.register_autoload_path(:endpoints, "blackbox/components/endpoints")
        Registry.register_autoload_path(:capabilities, "blackbox/components/capabilities")
        Registry.register_autoload_path(:mcp, "blackbox/components/mcp")
        Registry.register_autoload_path(:engines, "blackbox/components/engines")
        Registry.register_autoload_path(:services, "blackbox/components/services")
      end
    end
  end
end
