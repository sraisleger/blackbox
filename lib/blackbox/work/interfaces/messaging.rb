module Blackbox
	module Work
		module Interfaces
			class Messaging < Interface


				def send_message(message)
				  return false unless active?
				  @outbox.push(message)
				  publish_event(:message_sent, message)
				  true
				end

				def receive_message(message)
				  return false unless active?
				  @inbox.push(message)
				  publish_event(:message_received, message)
				  process_message(message)
				  true
				end

				protected

				def setup
				  @inbox = Queue.new
				  @outbox = Queue.new
				end

				def cleanup
				  process_remaining_messages
				end

				private

				def process_message(message)
				  result = @agent.process_message(message)
				  handle_result(result)
				end

				def process_remaining_messages
				  until @inbox.empty?
				    message = @inbox.pop
				    process_message(message)
				  end
				end

				def handle_result(result)
				  event_type = result.is_a?(Success) ? :operation_succeeded : :operation_failed
				  publish_event(event_type, result)
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
