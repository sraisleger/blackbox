module Blackbox
	module Work
		module Resources
			class Budget


				attr_reader :coin_balance, :allocations, :distributions

				def initialize(initial_balance: 0)
				  @coin_balance = initial_balance
				  @allocations = {}  # Planned resource usage
				  @distributions = {} # Actual resource usage
				  @locked_coins = 0  # Coins reserved for allocated resources
				end

				def allocate(resource:, units:)
				  cost = resource.cost_for(units)
				  return false unless can_allocate?(cost)

				  @allocations[resource.id] ||= { resource: resource, units: 0, cost: 0 }
				  @allocations[resource.id][:units] += units
				  @allocations[resource.id][:cost] += cost
				  @locked_coins += cost

				  true
				end

				def consume(resource:, units:)
				  return false unless can_consume?(resource, units)

				  @distributions[resource.id] ||= { resource: resource, units: 0, cost: 0 }
				  cost = resource.cost_for(units)

				  if resource.consume(units)
				    @distributions[resource.id][:units] += units
				    @distributions[resource.id][:cost] += cost
				    @coin_balance -= cost
				    @locked_coins -= cost
				    true
				  else
				    false
				  end
				end

				def release(resource:, units:)
				  return false unless @distributions[resource.id]
				  return false if @distributions[resource.id][:units] < units

				  cost = resource.cost_for(units)
				  resource.release(units)

				  @distributions[resource.id][:units] -= units
				  @distributions[resource.id][:cost] -= cost
				  @coin_balance += cost # Refund the coins

				  true
				end

				def add_coins(amount)
				  @coin_balance += amount
				end

				def available_coins
				  @coin_balance - @locked_coins
				end

				def usage_report
				  {
				    coin_balance: @coin_balance,
				    locked_coins: @locked_coins,
				    available_coins: available_coins,
				    allocations: @allocations.transform_values { |v| v.except(:resource) },
				    distributions: @distributions.transform_values { |v| v.except(:resource) }
				  }
				end

				private

				def can_allocate?(cost)
				  available_coins >= cost
				end

				def can_consume?(resource, units)
				  allocation = @allocations[resource.id]
				  return false unless allocation

				  distributed = @distributions[resource.id]&.fetch(:units, 0) || 0
				  remaining_allocated = allocation[:units] - distributed

				  units <= remaining_allocated
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
