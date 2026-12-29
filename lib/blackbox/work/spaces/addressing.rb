module Blackbox
	module Work
		module Spaces
			module Addressing
				class SimpleResult

					attr_reader :error, :code

					def initialize(success, value, error, code)
						@success = success
						@value = value
						@error = error
						@code = code
					end

					def success? = @success
					def failure? = !@success

					def value!
						raise "Result is a failure: #{@error}" unless @success

						@value
					end

					def value_or(default = nil)
						@success ? @value : (block_given? ? yield : default)
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
