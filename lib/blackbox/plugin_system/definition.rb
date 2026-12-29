# frozen_string_literal: true

module Blackbox
  module PluginSystem
    # Holds metadata about a plugin. Created by plugin.rb manifests via the DSL:
    #   Blackbox::PluginSystem.register("poker") do
    #     name "Poker"
    #     category [:interaction, :tool, :agent]
    #     add_interaction "Poker::Game"
    #     add_tool "EvaluateHand"
    #   end
    class Definition
      INTERACTION_CATEGORIES = [:interaction].freeze
      TOOL_CATEGORIES = [:tool].freeze
      AGENT_CATEGORIES = [:agent].freeze
      BEHAVIOR_CATEGORIES = [:behavior].freeze
      LLM_PROVIDER_CATEGORIES = [:llm_provider].freeze
      NO_VALUE = Object.new

      attr_reader :identifier, :entry_points
      attr_accessor :root_path

      def initialize(identifier)
        @identifier = identifier.to_s
        @version = "0.1.0"
        @author = "Blackbox"
        @description = ""
        @icon = "fa-solid fa-puzzle-piece"
        @category = [:general]
        @entry_points = []
        @frozen = false
      end

      [:name, :version, :author, :description, :icon].each do |field|
        define_method(field) do |value = NO_VALUE|
          return instance_variable_get("@#{field}") if value.equal?(NO_VALUE)

          instance_variable_set("@#{field}", value)
        end

        define_method("#{field}=") do |value|
          instance_variable_set("@#{field}", value)
        end
      end

      def category(value = NO_VALUE)
        return @category if value.equal?(NO_VALUE)

        @category = normalize_categories(value)
      end

      def category=(value)
        @category = normalize_categories(value)
      end

      # Entry point registration methods
      def add_interaction(klass, **opts)
        add_entry_point(:interaction, klass, **opts)
      end

      def add_tool(klass, **opts)
        add_entry_point(:tool, klass, **opts)
      end

      def add_agent(klass, **opts)
        add_entry_point(:agent, klass, **opts)
      end

      def add_behavior(klass, **opts)
        add_entry_point(:behavior, klass, **opts)
      end

      def add_llm_provider(klass, **opts)
        add_entry_point(:llm_provider, klass, **opts)
      end

      # Dashboard registration DSL
      #   dashboard "poker" do
      #     layout :game_table
      #     events "poker.**"
      #     hitl true
      #   end
      def dashboard(route_segment = nil, &block)
        @dashboard ||= {}
        return @dashboard if route_segment.nil? && block.nil?

        @dashboard[:route_segment] = route_segment.to_s if route_segment
        @dashboard[:layout] = :standard
        @dashboard[:hitl] = false
        @dashboard[:events] = "*"

        if block
          if block.arity == 1
            yield(@dashboard)
          else
            dsl = DashboardDSL.new(@dashboard)
            dsl.instance_eval(&block)
          end
        end
        @dashboard
      end

      def dashboard?
        @dashboard && @dashboard[:route_segment].present?
      end

      def dashboard_config
        @dashboard || {}
      end

      # Query methods for entry points by category
      def interaction_entry_points
        entry_points.select { |e| INTERACTION_CATEGORIES.include?(e.fetch(:category)) }
      end

      def interaction_plugin?
        interaction_entry_points.any? || category.map(&:to_sym).intersect?(INTERACTION_CATEGORIES)
      end

      def tool_entry_points
        entry_points.select { |e| TOOL_CATEGORIES.include?(e.fetch(:category)) }
      end

      def tool_plugin?
        tool_entry_points.any? || category.map(&:to_sym).intersect?(TOOL_CATEGORIES)
      end

      def agent_entry_points
        entry_points.select { |e| AGENT_CATEGORIES.include?(e.fetch(:category)) }
      end

      def agent_plugin?
        agent_entry_points.any? || category.map(&:to_sym).intersect?(AGENT_CATEGORIES)
      end

      def behavior_entry_points
        entry_points.select { |e| BEHAVIOR_CATEGORIES.include?(e.fetch(:category)) }
      end

      def behavior_plugin?
        behavior_entry_points.any? || category.map(&:to_sym).intersect?(BEHAVIOR_CATEGORIES)
      end

      def llm_provider_entry_points
        entry_points.select { |e| LLM_PROVIDER_CATEGORIES.include?(e.fetch(:category)) }
      end

      def llm_provider_plugin?
        llm_provider_entry_points.any? || category.map(&:to_sym).intersect?(LLM_PROVIDER_CATEGORIES)
      end

      def single_category_plugin?
        category.map(&:to_sym).uniq.length == 1 && entry_points.map { |e| e[:category] }.uniq.length <= 1
      end

      def freeze!
        @frozen = true
        self
      end

      def frozen?
        @frozen
      end

      def to_h
        {
          identifier: identifier,
          name: name,
          version: version,
          author: author,
          description: description,
          icon: icon,
          category: category,
          entry_points: entry_points,
          root_path: root_path&.to_s,
          dashboard: dashboard_config
        }
      end

      private

      def add_entry_point(category_key, klass, **attributes)
        entry = { category: category_key, class_name: klass.to_s }.merge(attributes.compact)
        @entry_points << entry
      end

      def normalize_categories(value)
        Array(value).flatten.compact.map(&:to_sym)
      end
    end

    # Simple DSL wrapper for the dashboard block. Provides method-based
    # setters (layout, events, hitl) that write into the dashboard hash.
    class DashboardDSL
      def initialize(config)
        @config = config
      end

      def layout(value)
        @config[:layout] = value.to_sym
      end

      def events(value)
        @config[:events] = value.to_s
      end

      def hitl(value)
        @config[:hitl] = !!value
      end

      def method_missing(name, *args, &block)
        return super unless args.length == 1
        @config[name] = args.first
      end

      def respond_to_missing?(name, include_private = false)
        true
      end
    end
  end
end
