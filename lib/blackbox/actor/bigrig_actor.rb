# frozen_string_literal: true

require 'leashed'

module Blackbox
  module Actor
    class BigRigActor < Agent::Base
      def initialize(bigrig_agent, **opts)
        super(
          name: bigrig_agent.respond_to?(:name) ? bigrig_agent.name : bigrig_agent.class.name,
          model: opts[:model] || :claude_45_sonnet,
          **opts
        )
        @bigrig_agent = bigrig_agent
        @tools = bigrig_agent.class.tools.map { |t| BigRigToolAdapter.new(t) } if bigrig_agent.class.respond_to?(:tools)
      end

      def execute_prompt(prompt, context)
        result = @bigrig_agent.process(prompt, context)
        { content: result[:content] || result.to_s, status: result[:status] || :ok }
      end

      def active?
        return super unless @bigrig_agent.respond_to?(:current_state)
        @bigrig_agent.current_state == :executing || @bigrig_agent.current_state == :planning
      end
    end

    class BigRigToolAdapter
      include Leashed::ToolContract if defined?(::Leashed::ToolContract)

      def initialize(bigrig_tool)
        @tool = bigrig_tool
      end

      def tool_name; @tool.name; end
      def tool_description; @tool.description; end
      def tool_parameters; @tool.parameters; end
      def execute(**args); @tool.call(**args); end
      def to_ruby_llm_tool; @tool.to_llm_tool; end
    end
  end
end
