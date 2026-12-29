module Blackbox
	module Work
		class InterfaceFactory

			attr_reader :workspace, :available_interfaces

			def initialize(workspace)
				@workspace = workspace
				@available_interfaces = {}
				@interface_cache = {}

				# Load and register interfaces
				load_interfaces
			end

			def create_interface_for_agent(agent, interface_name, options = {})
				interface_name = interface_name.to_sym
				return nil unless @available_interfaces.key?(interface_name)

				# Create a cache key for the agent and interface
				cache_key = "#{agent.id}:#{interface_name}"

				# If already created, return from cache
				return @interface_cache[cache_key] if @interface_cache.key?(cache_key)

				# Create new interface instance
				interface = InterfaceRegistry.create_interface(
					interface_name,
					agent: agent,
					workspace: @workspace,
					**options
				)

				# Cache the interface
				@interface_cache[cache_key] = interface if interface

				interface
			end

			def create_interfaces_for_role(agent, role, options = {})
				interfaces = {}
				configs = InterfaceRegistry.configs_for_role(role)

				configs.each do |interface_name, config|
					interface = create_interface_for_agent(
						agent,
						interface_name,
						options.merge(config)
					)

					interfaces[interface_name] = interface if interface
				end

				interfaces
			end

			def register_interface(name, interface_class, default_config = {})
				name = name.to_sym
				@available_interfaces[name] = {
					class: interface_class,
					default_config: default_config
				}

				# Register with the global registry as well
				InterfaceRegistry.register_interface(name, interface_class, default_config)
			end

			def has_interface?(name)
				@available_interfaces.key?(name.to_sym)
			end

			def clear_cache_for_agent(agent_id)
				agent_id = agent_id.to_s

				@interface_cache.keys.each do |key|
					if key.start_with?("#{agent_id}:")
						@interface_cache.delete(key)
					end
				end
			end

			def clear_cache
				@interface_cache = {}
			end

			private

			def load_interfaces
				# Load interfaces from registry
				InterfaceRegistry.available_interfaces.each do |name|
					@available_interfaces[name] = {
						class: get_interface_class(name),
						default_config: {}
					}
				end

				# Try to load from Chaingang if not already loaded
				if @available_interfaces.empty?
					InterfaceRegistry.load_chaingang_interfaces
					InterfaceRegistry.register_default_interfaces

					# Reload available interfaces
					InterfaceRegistry.available_interfaces.each do |name|
						@available_interfaces[name] = {
							class: get_interface_class(name),
							default_config: {}
						}
					end
				end
			end

			def get_interface_class(name)
				interface_class = nil

				# Try to find in Blackbox::Work::Interfaces namespace
				interface_class_name = name.to_s.camelize

				if Blackbox::Work::Interfaces.const_defined?(interface_class_name)
					interface_class = Blackbox::Work::Interfaces.const_get(interface_class_name)
				elsif defined?(Interfaces) && Interfaces.const_defined?(interface_class_name)
					interface_class = Interfaces.const_get(interface_class_name)
				end

				interface_class
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
