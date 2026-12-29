require 'rez'
module Blackbox
	module Wired
		module Routing
			class LocationHandler < Rez::UriHandler

				register "wired"

				protected

				def perform_resolution(path, context = {})
					dot_path = path.gsub("/", ".")
					stack    = StackRegistry.resolve_closest(dot_path)

					if stack
						Rez::Result.Success(stack)
					else
						Rez::Result.Failure(
							"No BehaviorStack registered for path: #{dot_path}",
							:not_found
						)
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
