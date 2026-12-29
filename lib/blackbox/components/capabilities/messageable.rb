module Blackbox
	module Components
		module Capabilities
			module Messageable

				def self.included(base)
					# Only call acts_as_messageable if the method is available
					if base.respond_to?(:acts_as_messageable)
						base.acts_as_messageable :required => [:topic, :body]
					end

					# messageable allows the agent to send and receive messages
					# messages are stored in the database and can be retrieved by other agents
				end

				def inbox 
					
				end
				
				def repo 
					# scope to the agent messages only 
 				end
				
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
