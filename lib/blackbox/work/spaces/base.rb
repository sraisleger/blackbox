module Blackbox
	module Work
		module Spaces
			class Base

				VALID_STATUSES = %i[ok processing error cancelled skipped held].freeze

				attr_reader :name, :options, :metadata

				def initialize(name = nil, **options)
					@name = name || self.class.name.split('::').last.downcase.to_sym
					@options = options
					@metadata = { created_at: Time.now, type: self.class.name }
				end

				# The Rack-like callable contract Returns [status, response, context]
				def call(context)
					started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

					validate_context!(context)
					status, response, context = execute(context)
					validate_status!(status)

					duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

					# Record execution in context if it supports pipeline tracking
					if context.respond_to?(:advance!)
						context.advance!(@name, status, duration)
					end

					[status, response || {}, context]
				rescue => e
					duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at
					handle_error(e, context, duration)
				end

				# Composition operators (aligned with Blackbox::Middleware patterns)
				def >>(other)
					ComposedWorkspace.new(self, other)
				end

				def |(other)
					FallbackWorkspace.new(self, other)
				end

				def to_s
					"#<#{self.class.name} name=#{@name}>"
				end

				def inspect
					"#<#{self.class.name} name=#{@name} options=#{@options}>"
				end

				private

				# Subclasses MUST implement this
				def execute(context)
					raise NotImplementedError, "#{self.class.name}#execute must be implemented"
				end

				def validate_context!(context)
					return if context.respond_to?(:[]) && context.respond_to?(:[]=)

					raise ArgumentError, "Context must respond to [] and []=, got #{context.class}"
				end

				def validate_status!(status)
					return if VALID_STATUSES.include?(status)

					raise ArgumentError, "Invalid status #{status.inspect}, must be one of: #{VALID_STATUSES.join(', ')}"
				end

				def handle_error(error, context, duration)
					context.advance!(@name, :error, duration) if context.respond_to?(:advance!)

					response = {
						error: error.message,
						error_class: error.class.name,
						backtrace: error.backtrace&.first(5)
					}

					[:error, response, context]
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
