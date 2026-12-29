# Blackbox Agent Registry
# Date: 2026-02-12
#
# Thread-safe registry for managing agent instances within a workspace.
# Pattern matches Tool::Registry but for agents.

require 'monitor'

module Blackbox
	module Agent
		class Registry
			include MonitorMixin

			# Class-level type registry for actor/agent classes
			# Register actor types at boot: Agent::Registry.register_type(:bigrig, Actor::BigRigActor)
			@type_registry = {}

			class << self
				attr_reader :type_registry

				def register_type(name, klass)
					@type_registry[name.to_sym] = klass
				end

				def resolve_type(name)
					@type_registry[name.to_sym]
				end

				def registered_types
					@type_registry.keys
				end
			end

			def initialize
				super() # MonitorMixin
				@agents = {}
				@agents_by_role = {}
			end

			# Register an agent instance
			def register(agent)
				synchronize do
					raise Error, "Agent already registered: #{agent.id}" if @agents.key?(agent.id)

					@agents[agent.id] = agent

					if agent.role
						@agents_by_role[agent.role.to_sym] ||= []
						@agents_by_role[agent.role.to_sym] << agent
					end

					Blackbox::EventBus.publish('agent.registered', {
						agent_id: agent.id,
						agent_name: agent.name,
						role: agent.role
					})

					agent
				end
			end

			# Unregister an agent by id
			def unregister(agent_id)
				synchronize do
					agent = @agents.delete(agent_id)
					return nil unless agent

					if agent.role
						@agents_by_role[agent.role.to_sym]&.delete(agent)
						@agents_by_role.delete(agent.role.to_sym) if @agents_by_role[agent.role.to_sym]&.empty?
					end

					Blackbox::EventBus.publish('agent.unregistered', {
						agent_id: agent.id,
						agent_name: agent.name
					})

					agent
				end
			end

			# Find agent by id
			def find(agent_id)
				synchronize { @agents[agent_id] }
			end

			# Find agent by name (first match)
			def find_by_name(name)
				synchronize { @agents.values.find { |a| a.name == name } }
			end

			# Find agents by role
			def find_by_role(role)
				synchronize { (@agents_by_role[role.to_sym] || []).dup }
			end

			# Get all active agents
			def active
				synchronize { @agents.values.select(&:active?) }
			end

			# Get all agents
			def all
				synchronize { @agents.values.dup }
			end

			# Count of registered agents
			def count
				synchronize { @agents.size }
			end

			# Check if an agent is registered
			def registered?(agent_id)
				synchronize { @agents.key?(agent_id) }
			end

			# Halt all agents
			def halt_all!
				synchronize do
					@agents.each_value do |agent|
						agent.halt! unless agent.idle? || agent.halted?
					rescue => e
						$stderr.puts "[Registry] Error halting #{agent.id}: #{e.message}"
					end
				end
			end

			# Stop all agents gracefully
			def stop_all!
				synchronize do
					@agents.each_value do |agent|
						agent.stop! unless agent.idle?
					rescue => e
						$stderr.puts "[Registry] Error stopping #{agent.id}: #{e.message}"
					end
				end
			end

			# Clear all agents
			def clear!
				synchronize do
					stop_all!
					@agents.clear
					@agents_by_role.clear
				end
			end

			# Snapshot for inspection
			def to_h
				synchronize do
					{
						count: @agents.size,
						active: @agents.values.count(&:active?),
						roles: @agents_by_role.transform_values(&:count),
						agents: @agents.values.map(&:to_h)
					}
				end
			end
		end
	end
end
