module Blackbox
	module Wired
		module Events
			module EventStore

				module_function

				def append(aggregate, event_type:, payload: {}, clock_source: nil)
					agg_id   = aggregate.respond_to?(:id) ? aggregate.id.to_s : aggregate.to_s
					agg_type = aggregate.respond_to?(:class) ? aggregate.class.name : aggregate.to_s
					seq      = next_sequence(agg_id)

					WiredEvent.create!(
						aggregate_type: agg_type,
						aggregate_id:   agg_id,
						event_type:     event_type.to_s,
						clock_source:   clock_source&.to_s,
						sequence:       seq,
						payload:        payload
					)
				end

				def stream_for(aggregate_id)
					WiredEvent.for_aggregate(aggregate_id.to_s)
				end

				def replay(aggregate)
					stream_for(aggregate.id).each do |e|
						aggregate.apply(e)
					rescue => e
						warn "[Blackbox::Wired::EventStore] Skipping malformed event #{e&.id}: #{e.message}"
						next
					end
					aggregate
				end

				def recent(limit: 50, event_type: nil, clock_source: nil)
					scope = WiredEvent.recent_first.limit(limit)
					scope = scope.of_type(event_type) if event_type
					scope = scope.from_clock(clock_source) if clock_source
					scope
				end

				private

				def next_sequence(aggregate_id)
					WiredEvent.where(aggregate_id: aggregate_id).count + 1
				end

				module_function :next_sequence
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
