module Blackbox
	module Components
		module Tools
			class BashTool < BaseTool

				BASH_DESCRIPTION = <<~DESC
				  Execute a bash command in the terminal.
				  * For long-running commands: Run in the background and redirect output to a file, e.g. `ruby app.rb > server.log 2>&1 &`.
				  * If bash returns exit code `-1`, the process is not finished. Send a second call with an empty command to retrieve logs, or send text to the process's STDIN, or send `ctrl+c` to interrupt.
				  * If execution times out, retry running the command in the background.
				DESC

				description BASH_DESCRIPTION

				arguments do
				  required(:command).filled(:string).description("The bash command to execute. Can be empty to view additional logs when previous exit code is `-1`. Can be `ctrl+c` to interrupt the currently running process.")
				  optional(:restart).filled(:bool).description("If true, restart the bash session before executing the command.")
				end

				def initialize
				  @session = nil
				end

				def call(command:, restart: false)
				  begin
				    if restart
				      @session&.stop
				      @session = BashSession.new
				      @session.start

				      return "Bash session has been restarted."
				    end

				    if @session.nil?
				      @session = BashSession.new
				      @session.start
				    end

				    # Handle special case for Ctrl+C
				    if command.downcase == "ctrl+c"
				      # In Ruby, we'd need to send the interrupt signal to the process
				      Process.kill("INT", @session.instance_variable_get(:@pid)) rescue nil
				      return "Sent interrupt signal to the process."
				    end

				    result = @session.run(command)
				    log_execution({ command: command, restart: restart }, result.to_s)
				    result.to_s
				  rescue => e
				    log_execution({ command: command, restart: restart }, nil, e)
				    "Error executing bash command: #{e.message}"
				  end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
