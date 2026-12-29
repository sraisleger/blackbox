module Blackbox
	module Work
		class WorkflowExecution < Obj

			# objs uses created_at/updated_at; the ported code reads created_on/updated_on
			alias_attribute :created_on, :created_at
			alias_attribute :updated_on, :updated_at

			# Maps from Obj schema to WorkflowExecution attributes:
			# - name: auto-generated name based on workflow name
			# - parent_id: workflow_id (workflow being executed)
			# - status: status (directly mapped - pending, running, completed, failed)
			# - summary: log (execution log content)
			# - content: target (the target for this execution)
			# - data: options and results
			# - created_on: created_at / started_at
			# - updated_on: updated_at / completed_at

			# Define jsonb_accessors for data
			jsonb_accessor :data,
			  options: [:json, default: {}],
			  results: [:json, default: {}]

			# Associations
			belongs_to :workflow, class_name: "Blackbox::Work::Flow::Workflow", foreign_key: :parent_id
			belongs_to :user, optional: true, foreign_key: :owner_id

			# Constants
			STATUSES = [
			  "pending",
			  "running",
			  "completed",
			  "failed",
			  "cancelled"
			]

			# Validations
			validates :parent_id, presence: true
			validates :status, inclusion: {in: STATUSES}

			# Scopes
			scope :recent, -> { order(created_on: :desc) }
			scope :pending, -> { where(status: "pending") }
			scope :running, -> { where(status: "running") }
			scope :completed, -> { where(status: "completed") }
			scope :failed, -> { where(status: "failed") }

			# Helper methods for compatibility
			def target
			  content
			end

			def target=(value)
			  self.content = value
			end

			def log
			  summary
			end

			def log=(value)
			  self.summary = value
			end

			# Execution timing methods
			def started_at
			  created_on
			end

			def completed_at
			  updated_on if completed? || failed?
			end

			# Calculate duration of execution
			def duration
			  return nil unless started_at.present?
			  return completed_at - started_at if completed_at.present?
			  return Time.current - started_at if running?
			  nil
			end

			# Status check methods
			def running?
			  status == "running"
			end

			def completed?
			  status == "completed"
			end

			def failed?
			  status == "failed"
			end

			def cancelled?
			  status == "cancelled"
			end

			def pending?
			  status == "pending"
			end

			# Execution control
			def start!
			  update(status: "running")
			end

			def complete!(results = {})
			  self.data = data.merge("results" => results)
			  update(status: "completed")
			end

			def fail!(error_message)
			  append_to_log("Error: #{error_message}")
			  update(status: "failed")
			end

			def cancel!
			  update(status: "cancelled")
			end

			# Append to the execution log
			def append_to_log(message)
			  current_log = summary || ""
			  self.summary = current_log + "\n#{Time.current}: #{message}"
			  save
			end

			# Get the path to the session storage
			def session_path
			  Rails.root.join(
			    "tmp/sessions",
			    "#{id}_#{created_on.to_i}"
			  )
			end

			# Ensure type is set correctly for new instances
			after_initialize do
			  self.type = "Blackbox::Work::WorkflowExecution" if type.blank?
			  self.status = "pending" if status.blank?
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
