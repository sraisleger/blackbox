module Blackbox
	module Components
		module Tools
			class PlanningTool < BaseTool

				PLANNING_TOOL_DESCRIPTION = <<~DESC
				  A planning tool that allows the agent to create and manage plans for solving complex tasks.
				  The tool provides functionality for creating plans, updating plan steps, and tracking progress.
				DESC

				description PLANNING_TOOL_DESCRIPTION

				arguments do
				  required(:command).filled(:string).value(included_in?: %w[create update list get set_active mark_step delete]).description('The command to execute. Available commands: create, update, list, get, set_active, mark_step, delete.')
				  optional(:plan_id).filled(:string).description('Unique identifier for the plan. Required for create, update, set_active, and delete commands. Optional for get and mark_step (uses active plan if not specified).')
				  optional(:title).filled(:string).description('Title for the plan. Required for create command, optional for update command.')
				  optional(:steps).value(:array).description('List of plan steps. Required for create command, optional for update command.')
				  optional(:step_index).filled(:integer).description('Index of the step to update (0-based). Required for mark_step command.')
				  optional(:step_status).filled(:string).value(included_in?: %w[not_started in_progress completed blocked]).description('Status to set for a step. Used with mark_step command.')
				  optional(:step_notes).filled(:string).description('Additional notes for a step. Optional for mark_step command.')
				end

				def initialize
				  @plans = {}  # Dictionary to store plans by plan_id
				  @current_plan_id = nil  # Track the current active plan
				end

				def call(command:, plan_id: nil, title: nil, steps: nil, step_index: nil, step_status: nil, step_notes: nil)
				  begin
				    # Use Ruby's case statement
				    case command
				    when 'create'
				      create_plan(plan_id, title, steps)
				    when 'update'
				      update_plan(plan_id, title, steps)
				    when 'list'
				      list_plans
				    when 'get'
				      get_plan(plan_id)
				    when 'set_active'
				      set_active_plan(plan_id)
				    when 'mark_step'
				      mark_step(plan_id, step_index, step_status, step_notes)
				    when 'delete'
				      delete_plan(plan_id)
				    else
				      "Unrecognized command: #{command}. Allowed commands are: create, update, list, get, set_active, mark_step, delete"
				    end
				  rescue => e
				    log_execution({command: command, plan_id: plan_id}, nil, e)
				    "Error: #{e.message}"
				  end
				end

				private

				# Create a new plan with the given ID, title, and steps
				def create_plan(plan_id, title, steps)
				  if plan_id.nil? || plan_id.empty?
				    raise "Parameter 'plan_id' is required for command: create"
				  end

				  if @plans.key?(plan_id)
				    raise "A plan with ID '#{plan_id}' already exists. Use 'update' to modify existing plans."
				  end

				  if title.nil? || title.empty?
				    raise "Parameter 'title' is required for command: create"
				  end

				  if steps.nil? || !steps.is_a?(Array) || steps.empty? || !steps.all? { |step| step.is_a?(String) }
				    raise "Parameter 'steps' must be a non-empty list of strings for command: create"
				  end

				  # Create a new plan with initialized step statuses
				  plan = {
				    plan_id: plan_id,
				    title: title,
				    steps: steps,
				    step_statuses: Array.new(steps.length, 'not_started'),
				    step_notes: Array.new(steps.length, '')
				  }

				  @plans[plan_id] = plan
				  @current_plan_id = plan_id  # Set as active plan

				  log_execution({command: 'create', plan_id: plan_id, title: title, steps: steps}, "Plan created successfully")

				  "Plan created successfully with ID: #{plan_id}\n\n#{format_plan(plan)}"
				end

				# Update an existing plan with new title or steps
				def update_plan(plan_id, title, steps)
				  if plan_id.nil? || plan_id.empty?
				    raise "Parameter 'plan_id' is required for command: update"
				  end

				  unless @plans.key?(plan_id)
				    raise "No plan found with ID: #{plan_id}"
				  end

				  plan = @plans[plan_id]

				  plan[:title] = title if title

				  if steps
				    unless steps.is_a?(Array) && steps.all? { |step| step.is_a?(String) }
				      raise "Parameter 'steps' must be a list of strings for command: update"
				    end

				    # Preserve existing step statuses for unchanged steps
				    old_steps = plan[:steps]
				    old_statuses = plan[:step_statuses]
				    old_notes = plan[:step_notes]

				    # Create new step statuses and notes
				    new_statuses = []
				    new_notes = []

				    steps.each_with_index do |step, i|
				      # If the step exists at the same position in old steps, preserve status and notes
				      if i < old_steps.length && step == old_steps[i]
				        new_statuses << old_statuses[i]
				        new_notes << old_notes[i]
				      else
				        new_statuses << 'not_started'
				        new_notes << ''
				      end
				    end

				    plan[:steps] = steps
				    plan[:step_statuses] = new_statuses
				    plan[:step_notes] = new_notes
				  end

				  log_execution({command: 'update', plan_id: plan_id, title: title, steps: steps}, "Plan updated successfully")

				  "Plan updated successfully: #{plan_id}\n\n#{format_plan(plan)}"
				end

				# List all available plans
				def list_plans
				  if @plans.empty?
				    return "No plans available. Create a plan with the 'create' command."
				  end

				  output = "Available plans:\n"
				  @plans.each do |plan_id, plan|
				    current_marker = plan_id == @current_plan_id ? " (active)" : ""
				    completed = plan[:step_statuses].count { |status| status == 'completed' }
				    total = plan[:steps].length
				    progress = "#{completed}/#{total} steps completed"
				    output += "• #{plan_id}#{current_marker}: #{plan[:title]} - #{progress}\n"
				  end

				  log_execution({command: 'list'}, "Listed #{@plans.size} plans")

				  output
				end

				# Get details of a specific plan
				def get_plan(plan_id)
				  if plan_id.nil? || plan_id.empty?
				    # If no plan_id is provided, use the current active plan
				    if @current_plan_id.nil?
				      raise "No active plan. Please specify a plan_id or set an active plan."
				    end
				    plan_id = @current_plan_id
				  end

				  unless @plans.key?(plan_id)
				    raise "No plan found with ID: #{plan_id}"
				  end

				  plan = @plans[plan_id]
				  log_execution({command: 'get', plan_id: plan_id}, "Retrieved plan")

				  format_plan(plan)
				end

				# Set a plan as the active plan
				def set_active_plan(plan_id)
				  if plan_id.nil? || plan_id.empty?
				    raise "Parameter 'plan_id' is required for command: set_active"
				  end

				  unless @plans.key?(plan_id)
				    raise "No plan found with ID: #{plan_id}"
				  end

				  @current_plan_id = plan_id
				  log_execution({command: 'set_active', plan_id: plan_id}, "Set active plan")

				  "Plan '#{plan_id}' is now the active plan.\n\n#{format_plan(@plans[plan_id])}"
				end

				# Mark a step with a specific status and optional notes
				def mark_step(plan_id, step_index, step_status, step_notes)
				  if plan_id.nil? || plan_id.empty?
				    # If no plan_id is provided, use the current active plan
				    if @current_plan_id.nil?
				      raise "No active plan. Please specify a plan_id or set an active plan."
				    end
				    plan_id = @current_plan_id
				  end

				  unless @plans.key?(plan_id)
				    raise "No plan found with ID: #{plan_id}"
				  end

				  if step_index.nil?
				    raise "Parameter 'step_index' is required for command: mark_step"
				  end

				  plan = @plans[plan_id]

				  if step_index < 0 || step_index >= plan[:steps].length
				    raise "Invalid step_index: #{step_index}. Valid indices range from 0 to #{plan[:steps].length - 1}."
				  end

				  if step_status && !%w[not_started in_progress completed blocked].include?(step_status)
				    raise "Invalid step_status: #{step_status}. Valid statuses are: not_started, in_progress, completed, blocked"
				  end

				  plan[:step_statuses][step_index] = step_status if step_status
				  plan[:step_notes][step_index] = step_notes if step_notes

				  log_execution({command: 'mark_step', plan_id: plan_id, step_index: step_index, step_status: step_status}, "Updated step status")

				  "Step #{step_index} updated in plan '#{plan_id}'.\n\n#{format_plan(plan)}"
				end

				# Delete a plan
				def delete_plan(plan_id)
				  if plan_id.nil? || plan_id.empty?
				    raise "Parameter 'plan_id' is required for command: delete"
				  end

				  unless @plans.key?(plan_id)
				    raise "No plan found with ID: #{plan_id}"
				  end

				  @plans.delete(plan_id)

				  # If the deleted plan was the active plan, clear the active plan
				  @current_plan_id = nil if @current_plan_id == plan_id

				  log_execution({command: 'delete', plan_id: plan_id}, "Deleted plan")

				  "Plan '#{plan_id}' has been deleted."
				end

				# Format a plan for display
				def format_plan(plan)
				  output = "Plan: #{plan[:title]} (ID: #{plan[:plan_id]})\n"
				  output += "=" * output.length + "\n\n"

				  # Calculate progress statistics
				  total_steps = plan[:steps].length
				  completed = plan[:step_statuses].count { |status| status == 'completed' }
				  in_progress = plan[:step_statuses].count { |status| status == 'in_progress' }
				  blocked = plan[:step_statuses].count { |status| status == 'blocked' }
				  not_started = plan[:step_statuses].count { |status| status == 'not_started' }

				  output += "Progress: #{completed}/#{total_steps} steps completed "
				  if total_steps > 0
				    percentage = (completed.to_f / total_steps) * 100
				    output += "(#{percentage.round(1)}%)\n"
				  else
				    output += "(0%)\n"
				  end

				  output += "Status: #{completed} completed, #{in_progress} in progress, #{blocked} blocked, #{not_started} not started\n\n"
				  output += "Steps:\n"

				  # Add each step with its status and notes
				  plan[:steps].each_with_index do |step, i|
				    status = plan[:step_statuses][i]
				    notes = plan[:step_notes][i]

				    status_symbol = {
				      'not_started' => '[ ]',
				      'in_progress' => '[→]',
				      'completed' => '[✓]',
				      'blocked' => '[!]'
				    }.fetch(status, '[ ]')

				    output += "#{i}. #{status_symbol} #{step}\n"
				    output += "   Notes: #{notes}\n" unless notes.empty?
				  end     
				  output
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
