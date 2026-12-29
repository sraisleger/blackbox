module Blackbox
	module Work
		class PipelineContext < Ops::Contexts::StateContainerContext

			attr_reader :pipeline_metadata

			def self.build(input = {})
				new(input)
			end

			def initialize(input = {}, parent = nil)
				@pipeline_metadata = {
					position: 0,
					total: 0,
					history: [],
					started_at: Time.now,
					completed_at: nil
				}
				super(input, parent)
			end

			# Record a workspace execution in the pipeline history
			def advance!(workspace_name, status, duration)
				@pipeline_metadata[:position] += 1
				@pipeline_metadata[:history] << {
					workspace: workspace_name,
					status: status,
					duration: duration,
					completed_at: Time.now
				}
			end

			# Create a snapshot at workspace boundaries
			def checkpoint
				@state_history << @values.dup
				self
			end

			# Pipeline position accessors
			def pipeline_position
				@pipeline_metadata[:position]
			end

			def pipeline_history
				@pipeline_metadata[:history]
			end

			def pipeline_started_at
				@pipeline_metadata[:started_at]
			end

			def pipeline_duration
				Time.now - @pipeline_metadata[:started_at]
			end

			# Mark pipeline as complete
			def complete!
				@pipeline_metadata[:completed_at] = Time.now
			end

			def completed?
				!@pipeline_metadata[:completed_at].nil?
			end

			# Create a protected view of this context (append-only for workspace boundaries)
			def protected_view
				Ops::Contexts::ProtectedContext.append_only(to_h, self)
			end

			# Create an immutable snapshot for configuration
			def frozen_snapshot
				Ops::Contexts::ImmutableContext.new(to_h)
			end

			def evaluate
				result = super
				result[:type] = 'pipeline'
				result[:pipeline] = @pipeline_metadata.dup
				result
			end

			def to_h
				result = super
				result[:_pipeline] = @pipeline_metadata.dup
				result
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
