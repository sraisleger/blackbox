# Base class for Blackbox tools
# Tools are capabilities that agents can use to interact with the system

module Blackbox
	module Tool
		class BaseTool
			class << self
				attr_accessor :tool_name, :tool_description, :tool_parameters

				def name(value = nil)
					value ? @tool_name = value : @tool_name
				end

				def description(value = nil)
					value ? @tool_description = value : @tool_description
				end

				def parameter(name, type:, description:, required: true, **options)
					@tool_parameters ||= []
					@tool_parameters << {
						name: name,
						type: type,
						description: description,
						required: required,
						**options
					}
				end

				# Convert to RubyLLM Tool format
				def to_ruby_llm_tool
					Class.new(RubyLLM::Tool) do
						description self.tool_description

						self.tool_parameters&.each do |param|
							param param[:name], required: param[:required]
						end

						define_method(:execute) do |**args|
							self.class.superclass.execute(**args)
						end
					end
				end

				# Generate JSON schema for tool
				def schema
					{
						name: tool_name,
						description: tool_description,
						parameters: {
							type: 'object',
							properties: parameters_schema,
							required: required_parameters
						}
					}
				end

				def parameters_schema
					return {} unless @tool_parameters

					@tool_parameters.each_with_object({}) do |param, hash|
						hash[param[:name]] = {
							type: param[:type],
							description: param[:description]
						}
					end
				end

				def required_parameters
					return [] unless @tool_parameters

					@tool_parameters.select { |p| p[:required] }.map { |p| p[:name] }
				end

				# Override in subclasses
				def execute(**args)
					raise NotImplementedError, "#{name} must implement execute method"
				end

				# Permission check - override in subclasses if needed
				def allowed?(workspace)
					true
				end
			end

			# Instance methods delegate to class methods
			def execute(**args)
				self.class.execute(**args)
			end

			def schema
				self.class.schema
			end

			def to_ruby_llm_tool
				self.class.to_ruby_llm_tool
			end
		end
	end
end
