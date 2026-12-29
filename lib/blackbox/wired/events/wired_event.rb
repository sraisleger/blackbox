module Blackbox
	module Wired
		module Events
			class WiredEvent < ::ActiveRecord::Base

				self.table_name = "wired_events"

				validates :event_type, presence: true

				scope :for_aggregate, ->(id) { where(aggregate_id: id.to_s).order(:sequence) }
				scope :of_type,        ->(t)  { where(event_type: t.to_s) }
				scope :since,          ->(ts) { where("created_at >= ?", ts) }
				scope :from_clock,     ->(src) { where(clock_source: src.to_s) }
				scope :recent_first,   ->     { reorder(created_at: :desc) }

				def apply(aggregate)
				  aggregate
				end
			end
		end
	end
end
