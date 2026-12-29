# frozen_string_literal: true

require "securerandom"
require "leashed"
require "thread"

module Blackbox
  # PluginRunner — bridges plugin interactions into the workspace/session system.
  # Instantiates a plugin's interaction class, wraps it in a workspace + session,
  # runs it in a background thread, and captures events for transcript display.
  class PluginRunner
    Run = Struct.new(:id, :plugin_identifier, :status, :events, :interaction,
                     :workspace, :session, :thread, :error,
                     :started_at, :completed_at, :params, keyword_init: true) do
      def to_h
        {
          id: id,
          plugin_identifier: plugin_identifier,
          status: status.to_s,
          event_count: events.length,
          started_at: started_at,
          completed_at: completed_at,
          error: error,
          params: params
        }
      end

      def duration
        return nil unless started_at
        (completed_at || Time.now) - started_at
      end

      def recent_events(limit = 50)
        events.last(limit)
      end
    end

    DEFAULT_PARAMS = {
      "poker" => { mode: :cash, num_players: 4, starting_stack: 1000,
                   small_blind: 10, big_blind: 20, max_hands: 10 },
      "crownfall" => { mode: :skirmish, num_factions: 4, max_rounds: 5 },
      "vault_race" => { max_ticks: 50 },
      "llminull" => {},
      "blackbox_demo" => {}
    }.freeze

    class << self
      def instance
        @instance ||= new
      end

      def run(plugin_identifier, params = {})
        instance.start_run(plugin_identifier, params)
      end

      def stop(run_id)
        instance.stop_run(run_id)
      end

      def find(run_id)
        instance.find_run(run_id)
      end

      def runs_for(plugin_identifier)
        instance.runs_for(plugin_identifier)
      end

      def all_runs
        instance.all_runs
      end
    end

    def initialize
      @runs = {}
      @mutex = Mutex.new
    end

    def start_run(plugin_identifier, params = {})
      # Leashed governance gate check
      if defined?(::Leashed) && Leashed.booted?
        gate = Leashed::Control::Gate.new(Leashed.config)
        gate.check!(action: :plugin_run, actor: plugin_identifier)
      end

      definition = Blackbox::PluginSystem.registry.find(plugin_identifier)
      raise "Plugin not found: #{plugin_identifier}" unless definition

      interaction_entry = definition.interaction_entry_points.first
      raise "No interaction entry point for #{plugin_identifier}" unless interaction_entry

      class_name = interaction_entry.fetch(:class_name)
      interaction_class = resolve_interaction_class(definition, class_name)
      raise "Cannot load interaction class: #{class_name}" unless interaction_class

      run_id = "run_#{SecureRandom.hex(8)}"
      merged_params = DEFAULT_PARAMS.fetch(plugin_identifier, {}).merge(params.symbolize_keys)

      run = Run.new(
        id: run_id,
        plugin_identifier: plugin_identifier,
        status: :starting,
        events: [],
        params: merged_params,
        started_at: Time.now
      )

      @mutex.synchronize { @runs[run_id] = run }

      event_pattern = definition.dashboard_config[:events] || "#{plugin_identifier}.**"
      subscription = subscribe_to_events(event_pattern, run)

      run.thread = Thread.new do
        Thread.current[:run_id] = run_id
        begin
          run.status = :running
          publish_run_event(run, "run.started")

          interaction = instantiate_interaction(interaction_class, merged_params)
          run.interaction = interaction

          run.workspace = create_workspace(plugin_identifier, run_id)
          run.session = Blackbox::Session::Session.create(
            workspace: run.workspace,
            metadata: { plugin: plugin_identifier, run_id: run_id, params: merged_params }
          )

          execute_interaction(interaction, merged_params)

          run.status = :completed
          run.completed_at = Time.now
          publish_run_event(run, "run.completed")
        rescue => e
          run.status = :failed
          run.error = e.message
          run.completed_at = Time.now
          publish_run_event(run, "run.failed", error: e.message)
        ensure
          EventBus.unsubscribe(subscription) if subscription
        end
      end

      run
    end

    def stop_run(run_id)
      run = @runs[run_id]
      return nil unless run

      if run.thread&.alive?
        run.status = :stopped
        run.completed_at = Time.now
        publish_run_event(run, "run.stopped")
        run.thread.kill
      end

      run
    end

    def find_run(run_id)
      @runs[run_id]
    end

    def runs_for(plugin_identifier)
      @runs.values.select { |r| r.plugin_identifier == plugin_identifier }
           .sort_by(&:started_at).reverse
    end

    def all_runs
      @runs.values.sort_by(&:started_at).reverse
    end

    private

    def resolve_interaction_class(definition, class_name)
      candidates = build_class_name_candidates(definition, class_name)

      candidates.each do |cn|
        begin
          klass = cn.constantize
          return klass if klass
        rescue NameError
          next
        end
      end

      load_plugin_files(definition)
      candidates.each do |cn|
        begin
          klass = cn.constantize
          return klass if klass
        rescue NameError
          next
        end
      end

      nil
    end

    def build_class_name_candidates(definition, class_name)
      cn = class_name.to_s
      identifier = definition.identifier

      candidates = [cn]

      plugin_module = identifier.camelize
      candidates << "Blackbox::#{plugin_module}::#{cn.split('::').last}"
      candidates << "Blackbox::#{plugin_module}::#{plugin_module}#{cn.split('::').last}"
      candidates << "Interactions::#{cn}"
      candidates << "Interactions::#{plugin_module}::#{cn.split('::').last}"

      if cn.include?("::")
        short = cn.split("::").last
        candidates << "Blackbox::#{plugin_module}::#{short}"
        candidates << "Blackbox::#{plugin_module}::#{plugin_module}#{short}"
      end

      candidates.uniq
    end

    def load_plugin_files(definition)
      return unless definition.root_path

      app_dir = definition.root_path.join("app")
      return unless app_dir.exist?

      %w[services models interactions agents tools behaviors].each do |subdir|
        dir = app_dir.join(subdir)
        next unless dir.exist?

        Dir.chdir(dir) do
          Dir.glob("**/*.rb").sort.each do |f|
            load File.expand_path(f)
          end
        end
      end
    end

    def resolve_class(class_name)
      class_name.to_s.constantize
    rescue NameError
      nil
    end

    def instantiate_interaction(klass, params)
      constructor_params = klass.instance_method(:initialize).parameters
      accepted_keys = constructor_params.select { |type, _| type == :keyreq || type == :key }.map(&:last)
      
      if accepted_keys.any?
        filtered = params.slice(*accepted_keys)
        klass.new(**filtered)
      elsif constructor_params.any? { |type, _| type == :keyrest }
        klass.new(**params)
      elsif constructor_params.empty? || constructor_params.all? { |type, _| type == :req || type == :opt }
        klass.new
      else
        klass.new(**params)
      end
    end

    def execute_interaction(interaction, params)
      if interaction.respond_to?(:play!)
        if params[:max_hands] && interaction.method(:play!).parameters.any?
          interaction.play!(max_hands: params[:max_hands])
        elsif params[:max_rounds] && interaction.method(:play!).parameters.any?
          interaction.play!(max_rounds: params[:max_rounds])
        else
          interaction.play!
        end
      elsif interaction.respond_to?(:run!)
        interaction.run!
      elsif interaction.respond_to?(:call)
        interaction.call({})
      else
        raise "Interaction #{interaction.class} has no play!, run!, or call method"
      end
    end

    def create_workspace(plugin_identifier, run_id)
      box_name = "#{plugin_identifier}_#{run_id}"
      Blackbox::Workspace.new(box_name: box_name)
    end

    def subscribe_to_events(pattern, run)
      EventBus.subscribe(pattern) do |event|
        @mutex.synchronize do
          run.events << {
            id: event.id,
            name: event.name,
            data: event.data,
            timestamp: event.timestamp
          }
        end
      end
    end

    def publish_run_event(run, event_name, **extra)
      EventBus.publish("plugin_runner.#{event_name}", {
        run_id: run.id,
        plugin: run.plugin_identifier,
        status: run.status
      }.merge(extra))
    end
  end
end
