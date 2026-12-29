module Blackbox
	module Work
		class InterfaceRegistry

			class << self
				def register_interface(name, interface_class, default_config = {})
					registry[name.to_sym] = {
						class: interface_class,
						default_config: default_config
					}
				end

				def configs_for_role(role)
					role_config = {}

					# Get default interfaces for the role from config
					if Blackbox::Work.default_interfaces && Blackbox::Work.default_interfaces[role]
						Blackbox::Work.default_interfaces[role].each do |interface_name|
							if registry.key?(interface_name)
								role_config[interface_name] = registry[interface_name][:default_config]
							end
						end
					end

					role_config
				end

				def create_interface(name, **options)
					name = name.to_sym
					return nil unless registry.key?(name)

					interface_info = registry[name]
					interface_info[:class].new(**options.merge(interface_info[:default_config]))
				end

				def available_interfaces
					registry.keys
				end

				def load_chaingang_interfaces
					# Register Chaingang interfaces
					if defined?(Interfaces)
						# Messaging interface
						if defined?(Interfaces::Messaging)
							register_interface(:messaging, Interfaces::Messaging, {
								buffer_size: 100
							})
						end

						# Chat interface
						if defined?(Interfaces::Chat)
							register_interface(:chat, Interfaces::Chat, {
								history_limit: 50
							})
						end

						# Memory interface
						if defined?(Interfaces::Memory)
							register_interface(:memory, Interfaces::Memory, {
								max_memories: 1000
							})
						end

						# Task Pool interface
						if defined?(Interfaces::TaskPool)
							register_interface(:task_pool, Interfaces::TaskPool, {
								max_tasks: 100
							})
						end

						# Report interface
						if defined?(Interfaces::Report)
							register_interface(:report, Interfaces::Report, {
								format: :markdown
							})
						end
					end
				end

				def register_default_interfaces
					# Register standard interfaces
					register_interface(:base, Blackbox::Work::Interfaces::Base, {})

					# Register messaging interface
					register_interface(:messaging, Blackbox::Work::Interfaces::Messaging, {
						buffer_size: 100
					})

					# Register file system interface
					register_interface(:fs, Blackbox::Work::Interfaces::FileSystem, {
						root_path: '/tmp',
						permissions: :read_write
					})

					# Register resource interface
					register_interface(:resource, Blackbox::Work::Interfaces::Resource, {
						quota_enabled: true
					})
				end

				private

				def registry
					@registry ||= {}
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
