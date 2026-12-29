# Blackbox Workspace - Sandboxed execution environment
# Provides file operations with permission-based access control
# Standalone implementation (does not depend on Work module)

require 'securerandom'
require 'fileutils'
require 'leashed'

module Blackbox
	class Workspace
		include Vent::Aggregate if defined?(Vent::Aggregate)

		attr_reader :root_path, :permissions, :box_name, :resource_limits, :created_at

		def initialize(root_path: Dir.pwd, permissions: {}, box_name: nil, resource_limits: {}, wired: false)
			@root_path = root_path
			@permissions = Permissions.new(permissions)
			@box_name = box_name || "workspace_#{SecureRandom.hex(4)}"
			@resource_limits = resource_limits
			@created_at = Time.now
			# Leashed gate check is performed in workspace_lifecycle.rb boot!
			init_wired! if wired
		end

		def self.create(root_path: Dir.pwd, **options)
			new(root_path: root_path, **options)
		end

		def self.from_config(config)
			new(
				root_path: config[:root_path] || Dir.pwd,
				permissions: config[:permissions] || {},
				box_name: config[:box_name],
				resource_limits: config[:resource_limits] || {}
			)
		end

		# Permission delegation
		def can_read?(path)
			@permissions.can_read?(path)
		end

		def can_write?(path)
			@permissions.can_write?(path)
		end

		def can_execute?(command)
			@permissions.can_execute?(command)
		end

		# File operations with permission checks
		def read_file(relative_path)
			raise PermissionError, "Read access denied: #{relative_path}" unless can_read?(relative_path)

			full_path = File.join(@root_path, relative_path)
			raise Error, "File not found: #{relative_path}" unless File.exist?(full_path)

			File.read(full_path)
		end

		def write_file(relative_path, content)
			raise PermissionError, "Write access denied: #{relative_path}" unless can_write?(relative_path)

			full_path = File.join(@root_path, relative_path)
			FileUtils.mkdir_p(File.dirname(full_path))
			File.write(full_path, content)

			EventBus.publish('workspace.file_written', {
				box_name: @box_name,
				path: relative_path,
				size: content.length
			})
		end

		def list_files(relative_path = '.')
			full_path = File.join(@root_path, relative_path)
			return [] unless Dir.exist?(full_path)

			Dir.entries(full_path).reject { |f| f.start_with?('.') }
		end

		# Snapshot workspace state
		def snapshot
			{
				root_path: @root_path,
				box_name: @box_name,
				permissions: @permissions.to_h,
				resource_limits: @resource_limits,
				created_at: @created_at,
				stats: {
					file_count: count_files,
					created_at: @created_at
				}
			}
		end

		def to_h
			snapshot
		end

		private

		def count_files
			Dir.glob(File.join(@root_path, '**', '*')).count { |f| File.file?(f) }
		rescue
			0
		end
	end
end
