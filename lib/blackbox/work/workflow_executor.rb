module Blackbox
	module Work
		class WorkflowExecutor


			attr_reader :execution, :workflow, :config, :context

			def initialize(execution)
			  @execution = execution
			  @workflow = execution.workflow
			  @config = workflow.to_roast_config
			  @context = {}
			end

			def execute
			  return false unless prepare_execution

			  begin
			    execution.update(status: "running", started_at: Time.current)

			    # Configure the Work session
			    session = create_roast_session

			    # Load tools for the session
			    load_tools(session)

			    # Execute each workflow step
			    results = execute_steps(session)

			    # Store results
			    execution.update(
			      results: results,
			      status: "completed",
			      completed_at: Time.current,
			      progress: 100
			    )

			    # Trigger any success callbacks
			    trigger_success_callbacks(results)

			    true
			  rescue => e
			    execution.update(
			      status: "failed",
			      error: "#{e.class.name}: #{e.message}",
			      completed_at: Time.current
			    )

			    # Trigger error callbacks
			    trigger_error_callbacks(e)

			    Rails.logger.error("Workflow execution failed: #{e.message}")
			    Rails.logger.error(e.backtrace.join("\n"))

			    false
			  ensure
			    cleanup_resources
			  end
			end

			def cancel
			  return false unless execution.running?

			  execution.update(
			    status: "cancelled",
			    completed_at: Time.current,
			    error: "Execution was cancelled by user"
			  )

			  cleanup_resources

			  true
			end

			private

			def prepare_execution
			  return false if execution.completed? || execution.failed? || execution.cancelled?

			  # Validate workflow configuration
			  unless workflow_valid?
			    execution.update(
			      status: "failed",
			      error: "Invalid workflow configuration",
			      completed_at: Time.current
			    )
			    return false
			  end

			  # Initialize context with options and target
			  @context = {
			    target: execution.target,
			    options: execution.options || {},
			    execution_id: execution.id,
			    workflow_id: workflow.id,
			    started_at: Time.current
			  }

			  true
			end

			def workflow_valid?
			  validator = WorkflowValidator.new(workflow)
			  if validator.valid?
			    true
			  else
			    errors = validator.errors.join(", ")
			    execution.update(error: "Workflow validation failed: #{errors}")
			    false
			  end
			end

			def create_roast_session
			  # Initialize a new Work session
			  model_config = workflow.model_config || {}
			  provider = defined?(Blackbox::LLM::Provider) ? Blackbox::LLM::Provider.default : nil
			 model = model_config["model"] || provider&.model || "anthropic/claude-haiku-4.5"

			  Blackbox::Session.new(
			    storage_path: File.join(
			      "tmp/sessions",
			      "workflow_#{workflow.id}_execution_#{execution.id}"
			    ),
			    model: model,
			    agent_name: workflow.name,
			    system_prompt: model_config["system_prompt"] || default_system_prompt
			  )
			end

			def load_tools(session)
			  # Get allowed tools for this workflow
			  allowed_tools = []

			  workflow.workflow_steps.each do |step|
			    if step.configuration && step.configuration["tools"].is_a?(Array)
			      allowed_tools += step.configuration["tools"]
			    end
			  end

			  allowed_tools.uniq!

			  # Register available tools with the session
			  allowed_tools.each do |tool_class_name|
			    tool_class = tool_class_name.constantize
			    session.register_tool(tool_class.new)
			  rescue NameError => e
			    Rails.logger.warn("Could not load tool: #{tool_class_name}, #{e.message}")
			  end
			end

			def execute_steps(session)
			  results = {}
			  total_steps = workflow.workflow_steps.count
			  completed_steps = 0

			  workflow.workflow_steps.ordered.each do |step|
			    step_config = step.configuration || {}

			    # Update progress
			    completed_steps += 1
			    progress = (completed_steps.to_f / total_steps * 100).to_i
			    execution.update(progress: progress)

			    # Execute the step
			    step_result = execute_step(session, step, step_config)

			    # Store result
			    results[step.name] = step_result

			    # Update context with results for subsequent steps
			    context[step.name] = step_result
			  end

			  results
			end

			def execute_step(session, step, config)
			  Rails.logger.info("Executing workflow step: #{step.name} (#{step.step_type})")

			  case step.step_type.to_s
			  when "llm", "generation", "analysis", "extraction"
			    # For LLM-based steps, use the prompt and get a response
			    prompt = config["prompt"] || "Perform the #{step.name} step"

			    # Replace any variables in the prompt with context values
			    prompt = replace_variables(prompt, context)

			    # Send to the LLM and get a response
			    session.chat(prompt)
			  when "code_execution"
			    # For code execution steps, run the code in the prompt
			    code = config["code"] || ""
			    code = replace_variables(code, context)

			    # Execute the code (with appropriate sandboxing)
			    execute_code(code)
			  when "conditional"
			    # For conditional steps, evaluate the condition
			    condition = config["condition"]
			    condition = replace_variables(condition, context)

			    # Evaluate the condition
			    evaluate_condition(condition) ? "Condition met" : "Condition not met"
			  when "tool"
			    # For tool execution steps, run the specified tool
			    tool_name = config["tool_name"]
			    tool_params = config["tool_params"] || {}

			    # Replace variables in parameters
			    tool_params.each do |key, value|
			      tool_params[key] = replace_variables(value.to_s, context) if value.is_a?(String)
			    end

			    # Execute the tool
			    execute_tool(session, tool_name, tool_params)
			  else
			    "Unknown step type: #{step.step_type}"
			  end
			end

			def replace_variables(text, context)
			  # Replace variables in the format {{variable_name}} with values from context
			  text.gsub(/\{\{([^}]+)\}\}/) do |match|
			    var_name = $1.strip
			    if context.key?(var_name)
			      context[var_name].to_s
			    else
			      match # Keep the original if not found
			    end
			  end
			end

			def execute_code(code)
			  # This would need proper sandboxing in a real implementation
			  # For security reasons, this is a very basic implementation
			  Rails.logger.warn("Code execution requested, but is disabled for security reasons")

			  "Code execution is disabled for security reasons. Code:\n\n#{code}"
			end

			def evaluate_condition(condition)
			  # Very simple condition evaluation
			  # In a real implementation, this would need to be more sophisticated and secure

			  # Simple regex-based evaluation for basic comparisons
			  if condition =~ /(\w+)\s*(==|!=|>|<|>=|<=)\s*(.+)/
			    var_name = $1
			    operator = $2
			    value = $3

			    return false unless context.key?(var_name)

			    case operator
			    when "=="
			      context[var_name].to_s == value
			    when "!="
			      context[var_name].to_s != value
			    when ">"
			      context[var_name].to_f > value.to_f
			    when "<"
			      context[var_name].to_f < value.to_f
			    when ">="
			      context[var_name].to_f >= value.to_f
			    when "<="
			      context[var_name].to_f <= value.to_f
			    else
			      false
			    end
			  else
			    # Default to false for unknown conditions
			    false
			  end
			rescue => e
			  Rails.logger.error("Error evaluating condition: #{e.message}")
			  false
			end

			def execute_tool(session, tool_name, params)
			  tool_response = session.execute_tool(tool_name, params)
			  tool_response.to_s
			rescue => e
			  "Tool execution failed: #{e.message}"
			end

			def trigger_success_callbacks(results)
			  # Placeholder for custom callbacks on successful execution
			  # In a real implementation, this could trigger other processes or notifications
			end

			def trigger_error_callbacks(error)
			  # Placeholder for custom callbacks on execution error
			  # In a real implementation, this could trigger alerts or recovery processes
			end

			def cleanup_resources
			  # Clean up any temporary resources
			  # This could include removing temporary files, etc.
			end

			def default_system_prompt
			  <<~PROMPT
			    You are a workflow executor who follows instructions precisely.
			    You will be given tasks to perform as part of a larger workflow.
			    For each task, you should:

			    1. Understand the objective of the task
			    2. Use the available tools to accomplish the task
			    3. Return the results in a clear and structured format
			    4. Be thorough and complete in your work

			    Your goal is to help the user complete this workflow successfully.
			  PROMPT
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
