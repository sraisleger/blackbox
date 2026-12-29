module Blackbox
	module Components
		module Tools
			class CmdRunnerTool < BaseTool

				# Max response length before truncation
				MAX_RESPONSE_LEN = 16000

				# Message added when content is truncated
				TRUNCATED_MESSAGE = "<response clipped><NOTE>To save on context only part of this file has been shown to you. You should retry this tool after you have searched inside the file with `grep -n` in order to find the line numbers of what you are looking for.</NOTE>"

				description 'Executes shell commands with timeout and safety restrictions.'

				arguments do
				  required(:command).filled(:string).description('The shell command to execute.')
				  optional(:timeout).filled(:float).description('Execution timeout in seconds (default: 120).')
				end

				def call(command:, timeout: 120.0)
				  if command.nil? || command.empty?
				    return "Error: No command provided"
				  end

				  # Check for dangerous commands (basic safety)
				  dangerous_patterns = [
				    /\brm\s+(-[rf]\s+)?\//,         # rm with root paths
				    /\bmkfs\b/,                      # filesystem formatting
				    /\bmount\b/,                     # mounting filesystems
				    /\bdd\b/,                        # direct disk access
				    /\b(shutdown|reboot|halt)\b/,    # system power commands
				    />\s*\/dev\/(sd|hd|nvme|xvd)/    # redirecting to block devices
				  ]

				  if dangerous_patterns.any? { |pattern| command =~ pattern }
				    return "Error: Command rejected for security reasons"
				  end

				  begin
				    # Use the asynchronous version for better process management
				    returncode, stdout, stderr = run_command(command, timeout: timeout)

				    result = format_command_result(returncode, stdout, stderr)
				    log_execution({command: command, timeout: timeout}, result)
				    result
				  rescue => e
				    error_result = "Error executing command: #{e.message}"
				    log_execution({command: command, timeout: timeout}, nil, e)
				    error_result
				  end
				end

				private

				# Format the command execution result as a string
				def format_command_result(returncode, stdout, stderr)
				  result = ["Command execution completed with return code: #{returncode}"]
				  result << "\nSTDOUT:\n#{stdout}" unless stdout.empty?
				  result << "\nSTDERR:\n#{stderr}" unless stderr.empty?
				  result << "\nStatus: #{returncode == 0 ? 'SUCCESS' : 'FAILED'}"

				  result.join('')
				end

				# Run a shell command asynchronously with a timeout
				def run_command(cmd, timeout: 120.0)
				  Async do |task|
				    begin
				      # Create a separate task for the process
				      process_task = task.async do
				        Async::Process.capture(cmd)
				      end

				      # Wait for the process with timeout
				      begin
				        Timeout.timeout(timeout) do
				          status, stdout, stderr = process_task.wait

				          # Return the result
				          [
				            status || 0,
				            maybe_truncate(stdout),
				            maybe_truncate(stderr)
				          ]
				        end
				      rescue Timeout::Error
				        # Kill the process task if it times out
				        process_task.stop

				        raise "Command '#{cmd}' timed out after #{timeout} seconds"
				      end
				    rescue => e
				      Rails.logger.error("Shell command error", error: e.message, command: cmd)
				      [1, "", e.message]
				    end
				  end.wait
				end

				# Truncate content and append a notice if content exceeds the specified length
				def maybe_truncate(content, truncate_after = MAX_RESPONSE_LEN)
				  return content if truncate_after.nil? || content.length <= truncate_after
				  content[0...truncate_after] + TRUNCATED_MESSAGE
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
