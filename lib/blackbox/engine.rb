# frozen_string_literal: true

require 'vent'
require 'rails'
require 'active_record/railtie'
require 'active_job/railtie'
require 'action_controller/railtie'
require 'action_view/railtie'
require 'action_cable/engine'

module Blackbox
  MOUNT_PATH = '/blackbox'

  class Engine < ::Rails::Engine
    isolate_namespace Blackbox

    config.generators do |g|
      g.test_framework :rspec
      g.assets false
      g.stylesheets false
      g.javascripts false
      g.helper false
    end

    initializer 'blackbox.configure_paths' do
      config.paths.add 'db/migrate', with: 'db/migrate'
    end

    initializer 'blackbox.inflections' do
      ActiveSupport::Inflector.inflections(:en) do |inflect|
        inflect.acronym 'LLM'
        inflect.acronym 'I18n'
        inflect.acronym 'MCP'
        inflect.acronym 'API'
        inflect.acronym 'HITL'
      end
    end

    initializer 'blackbox.locale_paths' do |app|
      app.config.i18n.load_path += Dir[root.join('config/locales/**/*.{yml,rb}')]
    end

    initializer 'blackbox.vent' do
      ::Vent::EventBus.config.bus_mode = :hybrid if defined?(::Vent::EventBus) && ::Vent::EventBus.respond_to?(:config)
    end

    initializer 'blackbox.leashed_bridge' do
      Blackbox::LeashedBridge.install! if defined?(Blackbox::LeashedBridge) && defined?(::Leashed)
    end

    # Discover and load plugins early so autoload paths are configured
    # before Zeitwerk finalizes. Skips during db:/assets: rake tasks.
    initializer 'blackbox.plugins', before: :finisher_hook do |app|
      next if rake_task?('db:', 'assets:')

      plugins_path = root.join('plugins')
      Blackbox::PluginSystem.load!(app.config, plugins_path) if plugins_path.exist?
    end

    config.to_prepare do
      Blackbox::Wired.install_event_bridge! if defined?(Blackbox::Wired) && Blackbox::Wired.active?

      # Development: reload plugin manifests on file change
      if Rails.env.development? && defined?(Blackbox::PluginSystem)
        plugin_root = Blackbox::Engine.root.join('plugins')
        if plugin_root.exist?
          reloader = ActiveSupport::FileUpdateChecker.new([], { plugin_root.to_s => ['rb'] }) do
            Blackbox::PluginSystem.reload_manifests!(Rails.application.config, plugin_root)
          end
          Rails.application.reloader.to_prepare do
            reloader.execute_if_updated
          end
        end
      end
    end

    # Safely check if running under a Rake task matching any prefix
    def rake_task?(*prefixes)
      return false unless defined?(::Rake)

      app = begin
        ::Rake.application
      rescue StandardError
        nil
      end
      return false unless app

      app.top_level_tasks&.any? { |t| prefixes.any? { |p| t.start_with?(p) } }
    end

    config.after_initialize do
      # Register BigRigActor type in Agent::Registry
      if defined?(Blackbox::Agent::Registry) && defined?(Blackbox::Actor::BigRigActor)
        Blackbox::Agent::Registry.register_type(:bigrig, Blackbox::Actor::BigRigActor)
      end

      # Wire Leashed.config.project_root to engine root when Leashed is active
      if defined?(::Leashed) && Leashed.booted? && Leashed.config.respond_to?(:project_root=)
        Leashed.config.project_root = root.to_s
      end

      # Activate Wired after AR + Vent are established
      unless ENV['BLACKBOX_WIRED'] == '0'
        begin
          Blackbox::Wired.activate!(boot: true) if defined?(Blackbox::Wired)
        rescue LoadError => e
          warn "[Blackbox::Engine] Wired activation skipped: #{e.message}"
        end
      end

      # Activate VentBridge if agent system is loaded
      if defined?(::Vent) && defined?(::Vent::EventBus) && defined?(Blackbox::Agent::VentBridge)
        begin
          Blackbox::Agent::VentBridge.new.activate!
        rescue StandardError => e
          warn "[Blackbox::Engine] VentBridge activation skipped: #{e.message}" if ENV['BLACKBOX_DEBUG']
        end
      end

      # Activate WorkBridge if Wired + Work are both loaded
      if defined?(Blackbox::Wired::WorkBridge) && defined?(Blackbox::Work)
        begin
          Blackbox::Wired::WorkBridge.install!
        rescue StandardError => e
          warn "[Blackbox::Engine] WorkBridge activation skipped: #{e.message}" if ENV['BLACKBOX_DEBUG']
        end
      end

      # Register plugin types and sync with database
      unless rake_task?('db:', 'assets:')
        begin
          Blackbox::PluginSystem.register_all_types!
          Blackbox::PluginSystem.sync_database!
        rescue StandardError => e
          warn "[Blackbox::Engine] Plugin system init skipped: #{e.message}" if ENV['BLACKBOX_DEBUG']
        end
      end

      # Initialize component registry (lazy-loaded, no components loaded at boot)
      if defined?(Blackbox::Components)
        Blackbox::Components.setup!
      end

      # EventBus → ActionCable bridge: broadcast all events to WebSocket clients
      if defined?(::ActionCable) && defined?(Blackbox::EventBus)
        Blackbox::EventBus.subscribe('*') do |event|
          ::ActionCable.server.broadcast(
            'blackbox:events:*',
            event: event.name,
            data: event.data,
            timestamp: event.timestamp.iso8601
          )
        rescue StandardError => e
          warn "[Blackbox::Engine] ActionCable broadcast error: #{e.message}" if ENV['BLACKBOX_DEBUG']
        end
      end
    end
  end
end
