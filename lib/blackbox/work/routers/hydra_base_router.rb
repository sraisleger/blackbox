require "dry/monads"

module Blackbox
	module Work
		module Routers
			class HydraBaseRouter
				include Dry::Monads[:result]

				attr_reader :endpoints, :options

				def initialize(options = {})
					@options = options
					@endpoints = {}
					@state = :initialized
					@capability_registry = {}
					setup
				end

				def setup
				end

				def register_endpoint(name, handler, endpoint = nil)
					@endpoints[name.to_sym] = { handler: handler, endpoint: endpoint }
					Success(endpoint)
				end

				def unregister_endpoint(name)
					data = @endpoints.delete(name.to_sym)
					return Failure("Endpoint not found: #{name}") unless data
					Success(data[:endpoint])
				end

				def register_capability(capability, agent)
					@capability_registry[capability.to_sym] ||= []
					@capability_registry[capability.to_sym] << agent
					Success(agent)
				end

				def unregister_capability(capability, agent)
					return Failure("Capability not registered") unless @capability_registry[capability.to_sym]
					@capability_registry[capability.to_sym].delete(agent)
					Success(agent)
				end

				def find_agent_for_capability(capability, options = {})
					agents = @capability_registry[capability.to_sym] || []
					return Failure("No agents with capability: #{capability}") if agents.empty?
					if options[:all]
						Success(agents)
					else
						agents.rotate!
						Success(agents.first)
					end
				end

				def route(message, from = nil, to = nil, options = {})
					from_endpoint = resolve_endpoint(from)
					to_endpoint = resolve_endpoint(to)
					return Failure("From endpoint not found: #{from}") unless from_endpoint
					return Failure("To endpoint not found: #{to}") unless to_endpoint
					deliver_message(message, from_endpoint, to_endpoint, options)
				end

				def start
					return Failure("Already started") if started?
					@state = :running
					Success(self)
				end

				def stop
					return Failure("Not running") unless started?
					@state = :stopped
					Success(self)
				end

				def started?
					@state == :running
				end

				def find_endpoint(name)
					@endpoints[name.to_sym]
				end

				def route_message(from:, to:, message:, **options)
					route(message, from, to, options)
				end

				protected

				def resolve_endpoint(endpoint_ref)
					return nil unless endpoint_ref
					case endpoint_ref
					when Symbol
						find_endpoint(endpoint_ref)
					when Hash
						endpoint_ref[:endpoint] || find_endpoint(endpoint_ref[:name])
					else
						@endpoints.values.find { |e| e[:handler] == endpoint_ref } || endpoint_ref
					end
				end

				def can_route?(from_endpoint, to_endpoint)
					true
				end

				def deliver_message(message, from_endpoint, to_endpoint, options = {})
					handler = to_endpoint[:handler]
					begin
						if handler.respond_to?(:receive_message)
							result = handler.receive_message(message, from: from_endpoint[:handler], options: options)
						elsif handler.respond_to?(:call)
							result = handler.call(message, from: from_endpoint[:handler], options: options)
						else
							return Failure("Handler does not implement receive_message or call")
						end
						Success(result)
					rescue => e
						Failure(e)
					end
				end
			end
		end
	end
end
