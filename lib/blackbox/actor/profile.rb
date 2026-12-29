require 'securerandom'

module Blackbox
  module Actor
    class Profile
      attr_reader :name, :role, :description, :id
      attr_reader :allowed_tools, :denied_tools, :instructions, :traits, :model, :metadata

      def initialize(name:, role: nil, description: nil, **options)
        @id = "profile_#{SecureRandom.hex(8)}"
        @name = name
        @role = role
        @description = description
        @allowed_tools = options[:allowed_tools] || :all
        @denied_tools = Array(options[:denied_tools])
        @instructions = Array(options[:instructions])
        @traits = Array(options[:traits])
        @model = options[:model]
        @metadata = options[:metadata] || {}
        @permissions_override = options[:permissions]

        yield self if block_given?
      end

      def allow_tool?(tool_name)
        return false if denied_tool?(tool_name)
        return true if @allowed_tools == :all
        @allowed_tools.map(&:to_sym).include?(tool_name.to_sym)
      end

      def denied_tool?(tool_name)
        @denied_tools.map(&:to_sym).include?(tool_name.to_sym)
      end

      def permissions_override
        @permissions_override
      end

      def add_instruction(text)
        @instructions << text
        self
      end

      def add_trait(trait)
        @traits << trait.to_sym unless @traits.include?(trait.to_sym)
        self
      end

      def allow_tool(tool)
        @allowed_tools = Array(@allowed_tools) unless @allowed_tools == :all
        @allowed_tools << tool.to_sym unless @allowed_tools.include?(tool.to_sym)
        self
      end

      def deny_tool(tool)
        @denied_tools << tool.to_sym unless @denied_tools.include?(tool.to_sym)
        self
      end

      def system_prompt_fragments
        parts = []
        parts << "You are #{@name}"
        parts << " with the role of #{@role}" if @role
        parts << "."
        parts.concat(@instructions) unless @instructions.empty?
        parts.join("\n\n")
      end

      def to_h
        {
          id: @id,
          name: @name,
          role: @role,
          description: @description,
          allowed_tools: @allowed_tools,
          denied_tools: @denied_tools,
          instructions: @instructions,
          traits: @traits,
          model: @model,
          metadata: @metadata
        }
      end

      def matches?(agent)
        return true if @traits.empty?
        return true unless agent.respond_to?(:traits)
        @traits.all? { |t| agent.traits.include?(t) }
      end

      # Registry for named profiles
      @registry = {}

      class << self
        def register(name, profile)
          @registry[name.to_sym] = profile
          profile
        end

        def lookup(name)
          @registry[name.to_sym]
        end

        def all
          @registry.dup
        end

        def clear_registry!
          @registry.clear
        end

        def define(name, **options, &block)
          profile = new(name: name, **options, &block)
          register(name, profile)
        end
      end
    end
  end
end
