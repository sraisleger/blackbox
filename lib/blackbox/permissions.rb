module Blackbox
	class Permissions
		attr_reader :read_patterns, :write_patterns, :execute_patterns, :deny_patterns

		def initialize(permissions = {})
			@read_patterns = normalize_patterns(permissions[:read] || [])
			@write_patterns = normalize_patterns(permissions[:write] || [])
			@execute_patterns = normalize_patterns(permissions[:execute] || [])
			@deny_patterns = normalize_patterns(permissions[:deny] || [])
		end

		def can_read?(path)
			return false if denied?(path)
			matches_any_pattern?(path, @read_patterns)
		end

		def can_write?(path)
			return false if denied?(path)
			matches_any_pattern?(path, @write_patterns)
		end

		def can_execute?(command)
			return false if denied?(command)
			matches_any_pattern?(command, @execute_patterns)
		end

		def allows?(tool)
			# Check if a tool is allowed based on its requirements
			# Tools can specify required permissions
			return true # Default permissive for Phase 0
		end

		def to_h
			{
				read: @read_patterns,
				write: @write_patterns,
				execute: @execute_patterns,
				deny: @deny_patterns
			}
		end

		private

		def normalize_patterns(patterns)
			Array(patterns).map { |p| glob_to_regex(p) }
		end

		def glob_to_regex(pattern)
			# Convert glob pattern to regex
			# ** matches zero or more path segments (including zero)
			# * matches zero or more chars except /
			# ? matches exactly one char except /
			
			parts = []
			pattern.split('/').each do |segment|
				if segment == '**'
					# ** can match zero or more directory levels
					# Use a placeholder for now
					parts << '__DOUBLESTAR__'
				else
					# Escape the segment, then unescape our wildcards
					escaped = Regexp.escape(segment)
					escaped = escaped
						.gsub(Regexp.escape('*'), '[^/]*')
						.gsub(Regexp.escape('?'), '[^/]')
					parts << escaped
				end
			end
			
			# Join with / and handle ** placeholders
			regex_pattern = parts.join('/')
			
			# Replace ** patterns:
			# **/ at start => optional prefix
			# /** at end => optional suffix
			# /** / in middle => optional middle section
			regex_pattern = regex_pattern
				.gsub('__DOUBLESTAR__/', '(.*/)?')
				.gsub('/__DOUBLESTAR__', '(/.*)?')
				.gsub('__DOUBLESTAR__', '.*')
			
			Regexp.new("^#{regex_pattern}$")
		end

		def matches_any_pattern?(string, patterns)
			return false if patterns.empty?
			patterns.any? { |pattern| string.match?(pattern) }
		end

		def denied?(path_or_command)
			return false if @deny_patterns.empty?
			matches_any_pattern?(path_or_command, @deny_patterns)
		end
	end
end
