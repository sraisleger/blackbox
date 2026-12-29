module Blackbox
	module Actor
		class Profile
			module WiredDimensions

				# Add a Wired dimension to this profile.
				#
				# @param name [Symbol] dimension name (:loc, :pref, :identity, :roles, etc.)
				# @param dimension_class [Class] the Blackbox::Wired::Dimensions::BaseDimension subclass
				# @param data [Hash] initial dimension data
				# @return [self] for chaining
				def add_wired_dimension(name, dimension_class, data = {})
				  return self unless Blackbox::Wired.active?

				  @wired_dimensions ||= {}
				  @wired_dimensions[name.to_sym] = dimension_class.new(data)
				  self
				end

				# Get a Wired dimension by name.
				#
				# @param name [Symbol] dimension name
				# @return [Blackbox::Wired::Dimensions::BaseDimension, nil]
				def wired_dimension(name)
				  return nil unless @wired_dimensions

				  @wired_dimensions[name.to_sym]
				end

				# Check if this profile has Wired dimensions.
				#
				# @return [Boolean]
				def wired_dimensions?
				  !!(@wired_dimensions && !@wired_dimensions.empty?)
				end

				# All Wired dimension names on this profile.
				#
				# @return [Array<Symbol>]
				def wired_dimension_names
				  @wired_dimensions ? @wired_dimensions.keys : []
				end

				# Aggregated state from all Wired dimensions.
				# Merges each dimension's state into a single hash.
				#
				# @return [Hash] aggregated dimensional state
				def wired_state
				  return {} unless wired_dimensions?

				  @wired_dimensions.each_with_object({}) do |(name, dim), state|
				    state[name] = dim.respond_to?(:state) ? dim.state : dim.to_h
				  end
				end

				# Augment system prompt with Wired dimensional context.
				# Called from system_prompt_fragments when Wired is active.
				#
				# @return [String] additional prompt text from dimensions
				def wired_prompt_fragments
				  return "" unless wired_dimensions?

				  fragments = []
				  @wired_dimensions.each do |name, dim|
				    if dim.respond_to?(:to_prompt)
				      fragments << dim.to_prompt
				    elsif dim.respond_to?(:state)
				      fragments << "#{name}: #{dim.state.inspect}"
				    end
				  end
				  fragments.join("\n")
				end

				# Override system_prompt_fragments to append Wired context
				def system_prompt_fragments
				  base = super
				  wired = wired_prompt_fragments
				  wired.empty? ? base : "#{base}\n\n#{wired}"
				end
			end

			prepend WiredDimensions
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
