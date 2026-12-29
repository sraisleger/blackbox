module Blackbox
	module Work
		class Workstation
			attr_reader :agent, :workspace, :state, :interfaces

			def initialize(agent, workspace: nil, role: nil)
			  @agent = agent
			  @workspace = workspace
			  @state = :initialized
			  @interfaces = {}
			  build_role_interface(role)
			end

			def open
			  return false if @state == :open
			  @state = :open
			  @interfaces.values.each(&:open)
			  true
			end

			def close
			  return false if @state == :closed
			  @interfaces.values.each(&:close)
			  @state = :closed
			  true
			end

			def method_missing(method, *args, &block)
			  interface = find_interface_for_method(method)
			  if interface
			    interface.public_send(method, *args, &block)
			  else
			    super
			  end
			end

			def respond_to_missing?(method, include_private = false)
			  find_interface_for_method(method) || super
			end

			def active?
			  @state == :open
			end

			def closed?
			  @state == :closed
			end

			private

			def build_role_interface(role)
			  role_config = role || :default
			  interface_configs = InterfaceRegistry.configs_for_role(role_config)
			  interface_configs.each do |name, config|
			    @interfaces[name] = InterfaceRegistry.create_interface(name, agent: @agent, workspace: @workspace, **config)
			  end
			end

			def find_interface_for_method(method)
			  @interfaces.values.find { |interface| interface.respond_to?(method) }
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
