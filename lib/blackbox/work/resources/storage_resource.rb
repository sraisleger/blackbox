module Blackbox
	module Work
		module Resources
			class StorageResource


				attr_reader :id, :name, :type, :cost_per_unit, :available_units
				#llm_input_token
				#llm_output_token
				#api_access 1.coin = 100 calls
				#llm_access 1.coin = 10000 tokens 

				def initialize(name:, type:, cost_per_unit:, available_units: Float::INFINITY)
				  @id = SecureRandom.uuid
				  @name = name
				  @type = type
				  @cost_per_unit = cost_per_unit
				  @available_units = available_units
				  @consumed_units = 0
				end

				def available?
				  @available_units > 0
				end

				def consume(units)
				  return false unless can_consume?(units)
				  @consumed_units += units
				  @available_units -= units
				  true
				end

				def release(units)
				  @consumed_units -= units
				  @available_units += units
				end

				def cost_for(units)
				  units * @cost_per_unit
				end

				def usage_stats
				  {
				    total_units: @available_units + @consumed_units,
				    available_units: @available_units,
				    consumed_units: @consumed_units,
				    utilization_rate: (@consumed_units.to_f / (@available_units + @consumed_units)) * 100
				  }
				end

				def process_request(request)
				  case request[:action]
				  when :consume
				    consume(request[:units])
				  when :release
				    release(request[:units])
				  when :query
				    usage_stats
				  else
				    raise ArgumentError, "Unknown request action: #{request[:action]}"
				  end
				end

				private

				def can_consume?(units)
				  units <= @available_units
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
