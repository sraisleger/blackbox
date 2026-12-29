module Blackbox
	module Work
		module Interfaces
			class FileSystem


				attr_reader :agent, :workspace, :state

				def initialize(agent:, workspace:, **options)
					@agent = agent
					@workspace = workspace
					@state = :initialized
					@options = options
				end

				def open
					@state = :open
					true
				end

				def close
					@state = :closed
					true
				end

				def connect 
					@state = :connected if connected?
				end 

				def connected?
					return 	test_connection(@agent.id)
				end  

				def active?
					@state == :open
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
