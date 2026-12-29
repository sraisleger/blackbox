module Blackbox
	module Work
		class WorkflowValidator


			ALLOWED_TOOLS = [
			  "Blackbox::Work::Tools::ReadFile",
			  "Blackbox::Work::Tools::WriteFile",
			  "Blackbox::Work::Tools::Grep",
			  "Blackbox::Work::Tools::CodingAgent",
			  "Blackbox::Work::Tools::Cmd"
			].freeze

			RESTRICTED_COMMANDS = [
			  "rm -rf",
			  "curl",
			  "wget",
			  "sudo",
			  "chmod"
			].freeze

			def initialize(yaml_content)
			  @yaml_content = yaml_content
			end

			def validate
			  # Parse the YAML
			  config = YAML.safe_load(@yaml_content)

			  # Validate tools
			  validate_tools(config)

			  # Validate commands
			  validate_commands(config)

			  # Return success
			  {valid: true}
			rescue => e
			  {valid: false, error: e.message}
			end

			private

			def validate_tools(config)
			  tools = config["tools"] || []

			  # Check for disallowed tools
			  disallowed_tools = tools.reject { |tool| ALLOWED_TOOLS.include?(tool) }

			  if disallowed_tools.any?
			    raise "Disallowed tools detected: #{disallowed_tools.join(", ")}"
			  end
			end

			def validate_commands(config)
			  steps = config["steps"] || []

			  steps.each do |step|
			    next unless step.is_a?(String) && step.start_with?("$(")

			    # Check for restricted commands
			    RESTRICTED_COMMANDS.each do |restricted|
			      if step.include?(restricted)
			        raise "Restricted command detected: #{restricted} in step: #{step}"
			      end
			    end
			  end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
