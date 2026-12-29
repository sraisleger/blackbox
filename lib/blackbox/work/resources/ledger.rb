module Blackbox
	module Work
		module Resources
			class Ledger


				attr_reader :workspace_id, :transactions

				def initialize(workspace_id)
				  @workspace_id = workspace_id
				  @transactions = []
				  @sequence = 0
				end

				def record_request(agent:, resource:, request:)
				  transaction = {
				    id: SecureRandom.uuid,
				    sequence: next_sequence,
				    timestamp: Time.now.utc,
				    agent_id: agent.id,
				    resource_id: resource.id,
				    action: request[:action],
				    units: request[:units],
				    cost: resource.cost_for(request[:units]),
				    status: :pending
				  }

				  @transactions << transaction
				  transaction
				end

				def record_allocation(agent:, resource:, units:, cost:)
				  record_transaction(
				    agent: agent,
				    resource: resource,
				    action: :allocate,
				    units: units,
				    cost: cost
				  )
				end

				def record_consumption(agent:, resource:, units:, cost:)
				  record_transaction(
				    agent: agent,
				    resource: resource,
				    action: :consume,
				    units: units,
				    cost: cost
				  )
				end

				def record_release(agent:, resource:, units:, cost:)
				  record_transaction(
				    agent: agent,
				    resource: resource,
				    action: :release,
				    units: units,
				    cost: cost
				  )
				end

				def update_transaction_status(transaction_id, status)
				  transaction = find_transaction(transaction_id)
				  return false unless transaction

				  transaction[:status] = status
				  true
				end

				def resource_summary(resource_id)
				  resource_txns = @transactions.select { |t| t[:resource_id] == resource_id }

				  {
				    total_consumed: sum_units_by_action(resource_txns, :consume),
				    total_released: sum_units_by_action(resource_txns, :release),
				    total_cost: sum_cost_by_action(resource_txns, :consume),
				    total_refunded: sum_cost_by_action(resource_txns, :release)
				  }
				end

				def agent_summary(agent_id)
				  agent_txns = @transactions.select { |t| t[:agent_id] == agent_id }

				  {
				    resources_used: agent_txns.map { |t| t[:resource_id] }.uniq,
				    total_cost: agent_txns.sum { |t| t[:cost] },
				    transaction_count: agent_txns.size,
				    actions: summarize_actions(agent_txns)
				  }
				end

				private

				def next_sequence
				  @sequence += 1
				end

				def record_transaction(agent:, resource:, action:, units:, cost:)
				  transaction = {
				    id: SecureRandom.uuid,
				    sequence: next_sequence,
				    timestamp: Time.now.utc,
				    agent_id: agent.id,
				    resource_id: resource.id,
				    action: action,
				    units: units,
				    cost: cost,
				    status: :completed
				  }

				  @transactions << transaction
				  transaction
				end

				def find_transaction(transaction_id)
				  @transactions.find { |t| t[:id] == transaction_id }
				end

				def sum_units_by_action(transactions, action)
				  transactions.select { |t| t[:action] == action }.sum { |t| t[:units] }
				end

				def sum_cost_by_action(transactions, action)
				  transactions.select { |t| t[:action] == action }.sum { |t| t[:cost] }
				end

				def summarize_actions(transactions)
				  transactions.group_by { |t| t[:action] }.transform_values(&:count)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
