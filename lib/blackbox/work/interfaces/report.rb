module Blackbox
	module Work
		module Interfaces
			class Report < Interface


				def submit_report(type, content, metadata = {})
				  return false unless active?

				  report = Report.new(
				    type: type,
				    content: content,
				    agent: @agent,
				    metadata: metadata.merge(default_metadata)
				  )

				  if @reporting.submit(report)
				    publish_event(:report_submitted, {
				      type: type,
				      report_id: report.id
				    })
				    true
				  else
				    false
				  end
				end

				def update_report(report_id, updates)
				  return false unless active?

				  if @reporting.update_report(report_id, updates)
				    publish_event(:report_updated, {
				      report_id: report_id,
				      updates: updates
				    })
				    true
				  else
				    false
				  end
				end

				protected

				def setup
				  @reporting = @workspace.reporting_service
				end

				private

				def default_metadata
				  {
				    workspace: @workspace.id,
				    timestamp: Time.now,
				    session: @workspace.current_session&.id
				  }
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
