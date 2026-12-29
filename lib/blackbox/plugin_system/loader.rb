# frozen_string_literal: true

module Blackbox
  module PluginSystem
    # Discovers plugins by scanning the plugins directory for plugin.rb manifests.
    # For each plugin, evaluates the manifest, sets root_path, and configures
    # Rails autoload/eager_load paths.
    class Loader
      # Subdirectories that get namespaced autoload paths for single-category plugins
      NAMESPACED_PLUGIN_SUBDIRS = {
        interaction_plugin?: ["models", "services", "interactions", "agents", "tools"],
        tool_plugin?: ["models", "services", "tools"],
        agent_plugin?: ["models", "agents"],
        behavior_plugin?: ["models", "services"],
        llm_provider_plugin?: ["models", "services"],
      }.freeze

      def initialize(app_config, plugins_path, registry)
        @app_config = app_config
        @plugins_path = Pathname.new(plugins_path)
        @registry = registry
      end

      def load_all!(configure_paths: true)
        return unless @plugins_path.exist?

        discover_manifests.each do |manifest_path|
          load_plugin(manifest_path, configure_paths:)
        end
      end

      private

      def discover_manifests
        Dir.glob(@plugins_path.join("**/plugin.rb"))
      end

      def load_plugin(manifest_path, configure_paths:)
        plugin_dir = File.dirname(manifest_path)
        previous_ids = @registry.all.map(&:identifier)

        load manifest_path

        definition = find_latest_definition(plugin_dir, previous_ids)
        return unless definition

        definition.root_path = Pathname.new(plugin_dir)
        configure_paths(definition) if configure_paths
      rescue StandardError => e
        if defined?(Rails.logger) && Rails.logger
          Rails.logger.error("Failed to load plugin from #{manifest_path}: #{e.message}")
        end
      end

      def find_latest_definition(plugin_dir, previous_ids)
        @registry.all.find { |d| d.root_path&.to_s == plugin_dir.to_s } ||
          @registry.all.reject { |d| previous_ids.include?(d.identifier) }.last
      end

      def configure_paths(definition)
        plugin_root = definition.root_path

        configure_migration_paths(plugin_root)
        configure_app_paths(definition, plugin_root)
        configure_lib_paths(plugin_root)
        configure_locale_paths(plugin_root)
        configure_view_paths(plugin_root)
        configure_javascript_paths(definition, plugin_root)
      end

      def configure_migration_paths(plugin_root)
        migrations_dir = plugin_root.join("db", "migrate")
        @app_config.paths["db/migrate"] << migrations_dir.to_s if migrations_dir.exist?
      end

      def configure_app_paths(definition, app_dir)
        return unless app_dir.exist?

        configure_standard_app_paths(definition, app_dir)
        configure_namespaced_paths(definition, app_dir)
      end

      def configure_standard_app_paths(definition, app_dir)
        ["models", "services", "controllers", "helpers", "jobs", "agents", "tools", "interactions", "behaviors", "components"].each do |subdir|
          path = app_dir.join(subdir)
          next unless path.exist? && !handled_by_custom_namespace_loader?(definition, subdir)

          append_config_path(:autoload_paths, path.to_s)
          append_config_path(:eager_load_paths, path.to_s)
        end
      end

      def append_config_path(key, value)
        paths = @app_config.public_send(key)
        return if paths.include?(value)

        @app_config.public_send("#{key}=", paths.dup << value)
      end

      def configure_locale_paths(plugin_root)
        locales_dir = plugin_root.join("config", "locales")
        @app_config.i18n.load_path += Dir[locales_dir.join("*.yml")] if locales_dir.exist?
      end

      def configure_lib_paths(plugin_root)
        lib_dir = plugin_root.join("lib")
        return unless lib_dir.exist?

        append_config_path(:autoload_paths, lib_dir.to_s)
        append_config_path(:eager_load_paths, lib_dir.to_s)
        push_to_zeitwerk(lib_dir)
      end

      def push_to_zeitwerk(lib_dir)
        return unless defined?(Rails) && Rails.respond_to?(:autoloaders) && Rails.autoloaders.main

        Rails.autoloaders.main.push_dir(lib_dir.to_s)
      end

      def configure_view_paths(plugin_root)
        views_dir = plugin_root.join("app", "views")
        @app_config.paths["app/views"] << views_dir.to_s if views_dir.exist?
      end

      def configure_javascript_paths(definition, plugin_root)
        js_dir = plugin_root.join("app", "javascript")
        return unless js_dir.exist?

        Rails.logger.info("[Blackbox] Plugin JS found at #{js_dir} (importmap integration pending)") if defined?(Rails.logger) && Rails.logger
      end

      def handled_by_custom_namespace_loader?(definition, subdir)
        return false if multi_category_plugin?(definition)

        NAMESPACED_PLUGIN_SUBDIRS.any? do |pred, dirs|
          definition.public_send(pred) && dirs.include?(subdir)
        end
      end

      def multi_category_plugin?(definition)
        [
          definition.interaction_plugin?,
          definition.tool_plugin?,
          definition.agent_plugin?,
          definition.behavior_plugin?,
          definition.llm_provider_plugin?
        ].count(true) > 1
      end

      def configure_namespaced_paths(definition, app_dir)
        return if multi_category_plugin?(definition)

        if definition.interaction_plugin?
          configure_namespaced_path(app_dir.join("interactions"), ensure_namespace(:Interactions))
          configure_namespaced_path(app_dir.join("agents"), ensure_namespace(:Interactions))
          configure_namespaced_path(app_dir.join("tools"), ensure_namespace(:Interactions))
          configure_namespaced_path(app_dir.join("models"), ensure_namespace(:Interactions))
          configure_namespaced_path(app_dir.join("services"), ensure_namespace(:Interactions))
        elsif definition.tool_plugin?
          configure_namespaced_path(app_dir.join("tools"), ensure_namespace(:Tools))
          configure_namespaced_path(app_dir.join("models"), ensure_namespace(:Tools))
          configure_namespaced_path(app_dir.join("services"), ensure_namespace(:Tools))
        elsif definition.agent_plugin?
          configure_namespaced_path(app_dir.join("agents"), ensure_namespace(:Agents))
          configure_namespaced_path(app_dir.join("models"), ensure_namespace(:Agents))
        elsif definition.behavior_plugin?
          configure_namespaced_path(app_dir.join("models"), ensure_namespace(:Behaviors))
          configure_namespaced_path(app_dir.join("services"), ensure_namespace(:Behaviors))
        elsif definition.llm_provider_plugin?
          configure_namespaced_path(app_dir.join("models"), ensure_namespace(:LlmProviders))
          configure_namespaced_path(app_dir.join("services"), ensure_namespace(:LlmProviders))
        end
      end

      def configure_namespaced_path(path, namespace)
        return unless path.exist?

        Rails.autoloaders.main.push_dir(path.to_s, namespace:)
      end

      def ensure_namespace(name)
        return Object.const_get(name) if Object.const_defined?(name, false)

        Object.const_set(name, Module.new)
      end
    end
  end
end
