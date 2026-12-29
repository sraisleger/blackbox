module Blackbox
	module Components
		module Capabilities
			module Procedural

				include OPS::Procedure

				step :preprocess
				step :processing
				step :postprocess

				#this can be a capability  of both agents and interactions  
				def self.description
					"This module is used to provide a procedure (workflow) to an agent. The agent then has a workflow that it must work through while the workgroup is attempting to follow the interaction workflow. When there are 2 different scales of workflow like that, the agent with the internal workflow process should spend their time managing that process and let the supervisor manage the interactive workflow."
				end	

				private 

				def preprocess
					puts 'Preparing'
				end 

				def processing
					puts 'Working'
				end 

				def postprocess 
					puts 'Finalizing'
				end 
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
