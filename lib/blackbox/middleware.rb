# Blackbox Middleware DSL
# Date: 2026-02-10
#
# Composable middleware layers with operator-based composition.
# Designed for Ruby 4.0 Box isolation when available.
#
# Operators:
#   layer_a >> layer_b   — Sequential composition (left to right)
#   layer_a | layer_b    — Fallback (try a, use b if a raises)
#   layer_a & condition  — Conditional (only run if condition passes)
#   [layer_a, layer_b]   — Parallel via ParallelLayer.new(...)
#
# Inspired by Elixir pipes and Rack middleware, adapted for
# event-driven signal processing with Itsi gateway integration.

module Blackbox
	module Middleware
		class Layer
			attr_reader :name, :callable

			def initialize(name, callable = nil, &block)
				@name = name
				@callable = callable || block
				raise ArgumentError, "Layer #{name} requires a callable or block" unless @callable
			end

			def call(env)
				@callable.call(env)
			end

			# Sequential composition: a >> b
			# Feeds output of self into other
			def >>(other)
				other = coerce(other)
				ComposedLayer.new(:"#{name}>>#{other.name}", [self, other])
			end

			# Fallback: a | b
			# Try self, use other if self raises
			def |(other)
				other = coerce(other)
				FallbackLayer.new(:"#{name}|#{other.name}", self, other)
			end

			# Conditional: layer & condition_proc
			# Only execute layer if condition returns truthy
			def &(condition)
				ConditionalLayer.new(:"#{name}?", self, condition)
			end

			def to_s = "Layer(#{name})"
			def inspect = "#<#{self.class} name=#{name}>"

			private

			def coerce(other)
				case other
				when Layer then other
				when Proc then Layer.new(:lambda, other)
				when Symbol then Layer.new(other) { |env| env.public_send(other) }
				else raise ArgumentError, "Cannot coerce #{other.class} into Layer"
				end
			end
		end

		class ComposedLayer < Layer
			attr_reader :layers

			def initialize(name, layers)
				@name = name
				@layers = layers.flatten
				# no callable needed, we override call
			end

			def call(env)
				@layers.reduce(env) { |result, layer| layer.call(result) }
			end

			# Extend existing composition
			def >>(other)
				other = coerce(other)
				ComposedLayer.new(:"#{name}>>#{other.name}", @layers + [other])
			end

			def layer_names = @layers.map(&:name)
		end

		class ParallelLayer < Layer
			attr_reader :layers

			def initialize(name, layers)
				@name = name
				@layers = layers
			end

			def call(env)
				threads = @layers.map do |layer|
					Thread.new { layer.call(env.dup) }
				end

				results = threads.map(&:value)

				# Merge hash results, or return array
				if results.all? { |r| r.is_a?(Hash) }
					results.reduce({}) { |acc, r| acc.merge(r) }
				else
					results
				end
			end
		end

		class FallbackLayer < Layer
			attr_reader :primary, :fallback

			def initialize(name, primary, fallback)
				@name = name
				@primary = primary
				@fallback = fallback
			end

			def call(env)
				@primary.call(env)
			rescue => e
				@fallback.call(env.respond_to?(:merge) ? env.merge(_fallback_error: e.message) : env)
			end
		end

		class ConditionalLayer < Layer
			attr_reader :layer, :condition

			def initialize(name, layer, condition)
				@name = name
				@layer = layer
				@condition = condition
			end

			def call(env)
				if @condition.call(env)
					@layer.call(env)
				else
					env # pass through unchanged
				end
			end
		end

		# Stack — builds a middleware pipeline with pattern matching
		class Stack
			attr_reader :name, :layers, :matchers

			def initialize(name = :default, &block)
				@name = name
				@layers = []
				@matchers = []
				instance_eval(&block) if block
			end

			# DSL: define a named layer
			def layer(name, &block)
				l = Layer.new(name, &block)
				@layers << l
				l
			end

			# DSL: pattern-matched layers
			def on(pattern, &block)
				matcher = Matcher.new(pattern)
				matcher.instance_eval(&block) if block
				@matchers << matcher
				matcher
			end

			# Build into a single callable
			def build
				->(env) {
					active = select_layers(env)
					active.reduce(env) { |e, layer| layer.call(e) }
				}
			end

			def call(env) = build.call(env)

			private

			def select_layers(env)
				matched = @matchers.select { |m| m.matches?(env) }.flat_map(&:layers)
				@layers + matched
			end
		end

		class Matcher
			attr_reader :pattern, :layers

			def initialize(pattern)
				@pattern = pattern
				@layers = []
			end

			def use(layer)
				@layers << layer
				self
			end

			def matches?(env)
				path = env.is_a?(Hash) ? (env[:path] || env['PATH_INFO'] || '') : ''

				case @pattern
				when Regexp then path.match?(@pattern)
				when String then path.start_with?(@pattern)
				when Proc then @pattern.call(env)
				else false
				end
			end
		end

		# DSL helper for building layers inline
		# Works as:  Blackbox::Middleware::DSL.layer(:name) { ... }
		# Or via:    extend Blackbox::Middleware::DSL
		module DSL
			module_function

			def layer(name, &block)
				Layer.new(name, &block)
			end

			def parallel(*layers, name: :parallel)
				ParallelLayer.new(name, layers)
			end

			def stack(name = :default, &block)
				Stack.new(name, &block)
			end

			# Convenience: retry a layer N times
			def retry_layer(layer, times:, name: nil)
				name ||= :"#{layer.name}*#{times}"
				Layer.new(name) do |env|
					attempt = 0
					begin
						attempt += 1
						layer.call(env)
					rescue => e
						raise e if attempt >= times
						retry
					end
				end
			end
		end
	end
end
