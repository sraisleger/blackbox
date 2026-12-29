module Blackbox
	module Work
		class WorkflowStep < Obj

			# objs stores the collective/workflow ref as group_id
			alias_attribute :collective_id, :group_id

			# Maps from Obj schema to WorkflowStep attributes:
			# - name: name (directly mapped)
			# - description: description (directly mapped)
			# - seq: position (sequence/order within the workflow)
			# - content: prompt (the prompt content for this step)
			# - collective_id: workflow_id (workflow this step belongs to)
			# - data: tools array and additional attributes
			# - settings: options for this step
			# - status: active/inactive state
			# - frmt: step_type (type of workflow step)

			# Define jsonb_accessors for data and settings
			jsonb_accessor :data,
			  tools: [:array, default: []]

			jsonb_accessor :settings,
			  options: [:json, default: {}]

			# Constants
			STEP_TYPES = [
			  "prompt",
			  "tool",
			  "command",
			  "parallel",
			  "raw_prompt"
			]

			# Associations
			belongs_to :workflow, class_name: "Blackbox::Work::Flow::Workflow", foreign_key: :group_id

			# Validations
			validates :name, presence: true
			validates :seq, presence: true, numericality: {only_integer: true}
			validates :frmt, inclusion: {in: STEP_TYPES}

			before_validation :set_default_position

			# Scopes
			scope :ordered, -> { order(seq: :asc) }
			scope :active, -> { where(status: "active") }

			# Helper methods for compatibility
			def position
			  seq
			end

			def position=(value)
			  self.seq = value
			end

			def step_type
			  frmt
			end

			def step_type=(value)
			  self.frmt = value
			end

			def configuration
			  settings || {}
			end

			def configuration=(value)
			  self.settings = value
			end

			def prompt
			  content
			end

			def prompt=(value)
			  self.content = value
			end

			# Activity status
			def active?
			  status == "active"
			end

			# Get prompt content
			def prompt_content
			  return nil unless frmt == "prompt" || frmt == "raw_prompt"
			  return File.read(prompt_file_path) if prompt_file.present?
			  settings&.dig("prompt_content") || content
			end

			# Get prompt file
			def prompt_file
			  settings&.dig("prompt_file")
			end

			def prompt_file=(value)
			  self.settings = (settings || {}).merge("prompt_file" => value)
			end

			# Get prompt file path
			def prompt_file_path
			  return nil unless prompt_file.present?
			  Rails.root.join("app", "roast", "prompts", "#{prompt_file}.md.erb")
			end

			# Ensure type is set correctly for new instances
			after_initialize do
			  self.type = "Blackbox::Work::WorkflowStep" if type.blank?
			  self.status = "active" if status.blank?
			  self.frmt = "prompt" if frmt.blank?
			end

			# Class methods
			def self.next_position_for(workflow_id)
			  where(collective_id: workflow_id).maximum(:seq).to_i + 1
			end

			private

			def set_default_position
			  self.seq ||= Blackbox::Work::WorkflowStep.where(collective_id: collective_id).maximum(:seq).to_i + 1
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
