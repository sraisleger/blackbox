module Blackbox
	module Components
		module Capabilities
			module RuleBound

				include Guise::Behavioral

				def self.included(base)
					puts "#{base} now has rule binding capabilities. Rules can be applied, toggled, and enforced."
				end

				def initialize(*args, **kwargs)
					@rules = {}               # Active rules hash: rule_id => rule
					@rule_states = {}         # Track rule states: rule_id => :established, :active, :inactive
					@rule_providers = []      # List of rule providers
					@rule_coordinators = []   # List of rule coordinators for streaming rules

					super if defined?(super)
				end

				def is_rule_bound?
					true
				end


				def list_rule_providers
					@rule_providers
				end

				def add_rules_provider(provider)
					@rule_providers << provider unless @rule_providers.include?(provider)
					provider
				end

				def remove_rules_provider(provider)
					@rule_providers.delete(provider)
				end

				def add_rule_coordinator(coordinator)
					@rule_coordinators << coordinator unless @rule_coordinators.include?(coordinator)
					coordinator.subscribe(self) if coordinator.respond_to?(:subscribe)
					coordinator
				end

				def remove_rule_coordinator(coordinator)
					coordinator.unsubscribe(self) if coordinator.respond_to?(:unsubscribe)
					@rule_coordinators.delete(coordinator)
				end

				# Rule Management

				def load_rules_from_file(file_path)
					return false unless File.exist?(file_path)

					rules_content = File.read(file_path)
					parsed_rules = parse_rules(rules_content, file_path)

					parsed_rules.each do |rule|
						add_rule(rule)
					end

					true
				end

				def load_rules_from_fisticuffs(ruleset_id: nil, ruleset_name: nil)
					# Find or create a rules provider for this ruleset
					provider = find_or_create_fisticuffs_provider(ruleset_id: ruleset_id, ruleset_name: ruleset_name)
					return false unless provider

					# Load rules from the Fisticuffs provider
					fisticuffs_rules = provider.ruleset&.rule_ids&.map { |id| Fisticuffs::Rule.find_by(id: id) }&.compact || []

					# Add each rule to the agent
					fisticuffs_rules.each do |rule|
						add_rule({id: "fisticuffs-#{rule.id}", content: rule.content, binding_level: rule.data&.dig('binding_level') || 'guideline', metadata: rule.data})
					end
				end 

				def add_rule(rule)
					rule_id = rule[:id] || SecureRandom.uuid
					@rules[rule_id] = rule
					@rule_states[rule_id] = :inactive
					rule_id
				end

				def remove_rule(rule_id)
					@rules.delete(rule_id)
					@rule_states.delete(rule_id)
					true
				end

				def list_rules
					@rules.values
				end

				def active_rules
					active_rule_ids = @rule_states.select { |_, state| state == :active }.keys
					active_rule_ids.map { |id| @rules[id] }.compact
				end

				# Rule Processing

				def establish_rule(rule_id)
					return false unless @rules.key?(rule_id)

					rule = @rules[rule_id]
					puts "Establishing rule: #{rule[:content]}"

					# Mark as established once acknowledged
					@rule_states[rule_id] = :established

					# Notify the agent that the rule needs acknowledgement
					notify_rule_establishment(rule)

					true
				end

				def acknowledge_rule(rule_id)
					return false unless @rules.key?(rule_id) && @rule_states[rule_id] == :established
					puts "Rule acknowledged: #{@rules[rule_id][:content]}"
					true
				end

				def toggle_rule_on(rule_id)
					return false unless @rules.key?(rule_id) && [:established, :inactive].include?(@rule_states[rule_id])

					@rule_states[rule_id] = :active
					puts "Rule activated: #{@rules[rule_id][:content]}"

					# Notify the agent that the rule is now active
					notify_rule_activation(@rules[rule_id])

					true
				end

				def toggle_rule_off(rule_id)
					return false unless @rules.key?(rule_id) && @rule_states[rule_id] == :active

					@rule_states[rule_id] = :inactive
					puts "Rule deactivated: #{@rules[rule_id][:content]}"

					# Notify the agent that the rule is now inactive
					notify_rule_deactivation(@rules[rule_id])

					true
				end

				def toggle_all_rules_on
					@rules.keys.each { |rule_id| toggle_rule_on(rule_id) }
				end

				def toggle_all_rules_off
					@rules.keys.each { |rule_id| toggle_rule_off(rule_id) }
				end

				# Rule Enforcement

				def enforce_rules(context = {})
					return [] unless @rule_providers.any?

					violations = []

					@rule_providers.each do |provider|
						if provider.respond_to?(:validate)
							# Use the provider to validate against rules
							result = provider.validate(self, context)

							# Add any violations
							if result && result[:metadata] && result[:metadata][:results]
								result[:metadata][:results].each do |rule_result|
									if rule_result[:applicable] && rule_result[:allowed] == false
										violations << {
											message: rule_result[:message],
											rule_id: rule_result[:rule_id],
											source: provider.name
										}
									end
								end
							end
						end
					end

					# Add any active direct rules
					active_rules.each do |rule|
						if rule[:enforce_proc].respond_to?(:call)
							begin
								valid = rule[:enforce_proc].call(context)
								unless valid
									violations << {
										message: rule[:content],
										rule_id: rule[:id],
										source: 'local'
									}
								end
							rescue => e
								puts "Error enforcing rule: #{e.message}"
							end
						end
					end
					violations
				end

				def allowed?(action, context = {})
					return true unless @rule_providers.any?

					@rule_providers.each do |provider|
						if provider.respond_to?(:allowed?)
							return false unless provider.allowed?(action, context.merge(agent: self))
						end
					end
					true
				end

				# Helper methods

				def notify_rule_establishment(rule)
					# Implementation depends on how you want to communicate with the agent
					# For example, it could add a message to the agent's inbox
					establish_message = "Please acknowledge this rule by replying with '#{rule[:id]}: acknowledged': #{rule[:content]}"

					if respond_to?(:message)
						message({topic: "Rule Establishment Required", body: establish_message})
					else
						puts establish_message
					end
				end


				def notify_rule_activation(rule)
					activation_message = "Rule activated and now in effect: #{rule[:content]}"

					if respond_to?(:message)
						message({topic: "Rule Activated", body: activation_message})
					else
						puts activation_message
					end
				end

				def notify_rule_deactivation(rule)
					deactivation_message = "Rule deactivated: #{rule[:content]}"

					if respond_to?(:message)
						message({topic: "Rule Deactivated", body: deactivation_message})
					else
						puts deactivation_message
					end
				end

				private

				def parse_rules(content, source)
					# Simple parsing for different rule formats
					if source.end_with?('.windsurfrules')
						parse_windsurfrules(content)
					elsif source.end_with?('.json')
						JSON.parse(content, symbolize_names: true)
					else
						# Default to simple line-by-line rules
						content.split("\n").map.with_index do |line, i|
							next if line.strip.empty? || line.start_with?('#')

							{
								id: "rule-#{i + 1}",
								content: line.strip,
								binding_level: 'mandatory',
								metadata: { source: source }
							}
						end.compact
					end
				end

				def parse_windsurfrules(content)
					rules = []
					rule_id = 1

					content.each_line do |line|
						line = line.strip
						next if line.empty? || line.start_with?('#')

						# Skip headers
						next if line.start_with?('##')

						# Process rule lines (typically starting with '-')
						if line.start_with?('-')
							rule = line[1..-1].strip

							# Extract reference code if available
							reference = nil
							if rule.include?('(:')
								rule_parts = rule.split('(:')
								rule = rule_parts.first.strip
								reference = rule_parts.last.gsub(')', '').strip
							end

							rules << {
								id: "windsurfrules-#{rule_id}",
								content: rule,
								binding_level: 'mandatory',
								metadata: { reference: reference, source: 'windsurfrules' }
							}

							rule_id += 1
						end
					end

					rules
				end

				def find_or_create_fisticuffs_provider(ruleset_id: nil, ruleset_name: nil)
					# Check if we already have this provider
					existing = @rule_providers.find do |provider|
						provider.is_a?(Fisticuffs::Providers::RulesetProvider) && ((ruleset_id && provider.ruleset.id == ruleset_id) || (ruleset_name && provider.ruleset.name == ruleset_name))
					end

					return existing if existing

					# Create a new provider if not found
					provider = Fisticuffs::Providers::RulesetProvider.new(ruleset_id: ruleset_id, ruleset_name: ruleset_name)
					add_rules_provider(provider) if provider.ruleset
					provider
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
