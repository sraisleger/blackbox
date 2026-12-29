# frozen_string_literal: true

require_relative "plugin_system/definition"
require_relative "plugin_system/registry"
require_relative "plugin_system/dashboard_registry"
require_relative "plugin_system/loader"
require_relative "plugin_system/configurator"

module Blackbox
  # Central plugin system for Blackbox.
  # Discovers, loads, and manages plugins from the plugins/ directory.
  # Each plugin is a self-contained directory with a plugin.rb manifest
  # that registers metadata and entry points via a DSL.
  module PluginSystem
    class Error < StandardError; end

    class << self
      # Returns the global plugin registry
      def registry
        @registry ||= Registry.new
      end

      # Returns the global dashboard registry
      def dashboard_registry
        @dashboard_registry ||= DashboardRegistry.new
      end

      # Discovers and loads all plugins from the given path.
      # Called during Rails boot.
      def load!(app_config, plugins_path)
        Loader.new(app_config, plugins_path, registry).load_all!
      end

      # Reloads plugin manifests at runtime (development).
      def reload_manifests!(app_config, plugins_path)
        registry.clear_definitions!

        reset_type_registries!

        Loader.new(app_config, plugins_path, registry).load_all!(configure_paths: false)
        register_all_types!
        sync_database!
      end

      # Syncs the registry with the database.
      def sync_database!
        return unless defined?(::Blackbox::Plugin) && ::Blackbox::Plugin.table_exists?

        registry.sync_with_database!
      end

      # DSL entry point used by plugin.rb manifests
      def register(identifier, &block)
        definition = Definition.new(identifier)
        if block
          if block.arity == 1
            yield(definition)
          else
            definition.instance_eval(&block)
          end
        end
        definition.freeze!
        registry.register(definition)
        definition
      end

      # Registers all type entries for all categories.
      # Called after Zeitwerk is ready (after_initialize).
      def register_all_types!
        register_interaction_types!
        register_tool_types!
        register_agent_types!
        register_behavior_types!
        register_llm_provider_types!
        register_dashboards!
      end

      def register_dashboards!
        dashboard_registry.clear!
        registry.all.each do |definition|
          dashboard_registry.register(definition)
        end
      end

      def register_interaction_types!
        return unless defined?(InteractionPlugin)

        registry.all.to_a.each do |definition|
          definition.interaction_entry_points.each do |entry|
            class_name = normalize_class_name(entry.fetch(:class_name), "Interactions")
            metadata = plugin_metadata_for(definition:, class_name:)

            InteractionPlugin.register(
              metadata.fetch(:key),
              class_name,
              label: metadata.fetch(:label),
              icon: metadata.fetch(:icon),
              description: metadata.fetch(:description)
            )
          end
        end
      end

      def register_tool_types!
        return unless defined?(ToolPlugin)

        registry.all.to_a.each do |definition|
          definition.tool_entry_points.each do |entry|
            class_name = normalize_class_name(entry.fetch(:class_name), "Tools")
            metadata = plugin_metadata_for(definition:, class_name:)

            ToolPlugin.register(
              metadata.fetch(:key),
              class_name,
              label: metadata.fetch(:label),
              icon: metadata.fetch(:icon),
              description: metadata.fetch(:description)
            )
          end
        end
      end

      def register_agent_types!
        return unless defined?(AgentPlugin)

        registry.all.to_a.each do |definition|
          definition.agent_entry_points.each do |entry|
            class_name = normalize_class_name(entry.fetch(:class_name), "Agents")
            metadata = plugin_metadata_for(definition:, class_name:)

            AgentPlugin.register(
              metadata.fetch(:key),
              class_name,
              label: metadata.fetch(:label),
              icon: metadata.fetch(:icon),
              description: metadata.fetch(:description)
            )
          end
        end
      end

      def register_behavior_types!
        return unless defined?(BehaviorPlugin)

        registry.all.to_a.each do |definition|
          definition.behavior_entry_points.each do |entry|
            class_name = normalize_class_name(entry.fetch(:class_name), "Behaviors")
            metadata = plugin_metadata_for(definition:, class_name:)

            BehaviorPlugin.register(
              metadata.fetch(:key),
              class_name,
              label: metadata.fetch(:label),
              icon: metadata.fetch(:icon),
              description: metadata.fetch(:description)
            )
          end
        end
      end

      def register_llm_provider_types!
        return unless defined?(LlmProviderPlugin)

        registry.all.to_a.each do |definition|
          definition.llm_provider_entry_points.each do |entry|
            class_name = normalize_class_name(entry.fetch(:class_name), "LlmProviders")
            metadata = plugin_metadata_for(definition:, class_name:)

            LlmProviderPlugin.register(
              metadata.fetch(:key),
              class_name,
              label: metadata.fetch(:label),
              icon: metadata.fetch(:icon),
              description: metadata.fetch(:description)
            )
          end
        end
      end

      # Resets the registry (useful for testing)
      def reset!
        @registry = Registry.new
        @dashboard_registry = DashboardRegistry.new
        reset_type_registries!
      end

      private

      def reset_type_registries!
        InteractionPlugin.reset! if defined?(InteractionPlugin)
        ToolPlugin.reset! if defined?(ToolPlugin)
        AgentPlugin.reset! if defined?(AgentPlugin)
        BehaviorPlugin.reset! if defined?(BehaviorPlugin)
        LlmProviderPlugin.reset! if defined?(LlmProviderPlugin)
      end

      def normalize_class_name(class_name, namespace)
        raw = class_name.to_s
        return raw if raw.include?("::")

        "#{namespace}::#{raw}"
      end

      def plugin_metadata_for(definition:, class_name:)
        {
          key: klass_key_for(class_name) || definition.identifier,
          label: klass_label_for(class_name) || definition.name,
          icon: klass_icon_for(class_name) || definition.icon,
          description: klass_description_for(class_name) || definition.description
        }
      end

      def klass_key_for(class_name)
        klass = safe_constantize(class_name)
        return nil unless klass

        return klass.key.to_s.presence if klass.respond_to?(:key)
        return klass.type_key.to_s.presence if klass.respond_to?(:type_key)

        nil
      end

      def klass_label_for(class_name)
        klass = safe_constantize(class_name)
        return nil unless klass

        return klass.label.presence if klass.respond_to?(:label)
        return klass.type_label.presence if klass.respond_to?(:type_label)

        nil
      end

      def klass_icon_for(class_name)
        klass = safe_constantize(class_name)
        return nil unless klass

        return klass.icon.presence if klass.respond_to?(:icon)
        return klass.type_icon.presence if klass.respond_to?(:type_icon)

        nil
      end

      def klass_description_for(class_name)
        klass = safe_constantize(class_name)
        return nil unless klass

        return klass.description.presence if klass.respond_to?(:description)

        nil
      end

      def safe_constantize(class_name)
        class_name.constantize
      rescue NameError
        nil
      end
    end
  end
end
