module Blackbox
	module Wired
		module I18nIntegration

			class << self
			  # @return [Blackbox::Wired::I18n::AgentPromptBuilder]
			  def create_prompt_builder(mapper: nil)
			    Blackbox::Wired::I18n::AgentPromptBuilder.new(mapper: mapper)
			  end

			  # @param root_path [String, nil] filesystem root for namespace mapping
			  # @return [Blackbox::Wired::I18n::FileSystemMapper]
			  def create_file_mapper(root_path = nil)
			    Blackbox::Wired::I18n::FileSystemMapper.new(root_path)
			  end

			  # Build a location-aware prompt for an agent at a file path.
			  #
			  # @param agent [Object]
			  # @param file_path [String]
			  # @return [String]
			  def build_prompt_for_file(agent:, file_path:)
			    create_prompt_builder.build_for_file(agent: agent, file_path: file_path)
			  end
			end
		end
	end
end
