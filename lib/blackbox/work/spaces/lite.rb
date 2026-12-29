module Blackbox
	module Work
		module Spaces
			class Lite < Base

				attr_reader :root_path, :permissions, :box_name, :resource_limits, :created_at

				def initialize(root_path: Dir.pwd, permissions: {}, box_name: nil, resource_limits: {}, name: nil, **options)
					super(name: name, **options)

					@root_path = root_path
					@permissions = permissions.is_a?(Blackbox::Permissions) ? permissions : Blackbox::Permissions.new(permissions)
					@box_name = box_name || "workspace_#{SecureRandom.hex(4)}"
					@resource_limits = resource_limits
					@created_at = Time.now
				end

				# Pipeline contract — env is a PipelineContext or compatible hash
				def call(env)
					started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)

					result = run_workspace(env)
					duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

					env.advance!(@name, :ok, duration) if env.respond_to?(:advance!)

					[:ok, result.merge(workspace_id: @id, box_name: @box_name), env]
				rescue RuntimeError => e
					[:error, { error: e.message, type: :permission_denied, workspace_id: @id }, env]
				rescue => e
					[:error, { error: e.message, workspace_id: @id }, env]
				end

				# -- Factory helpers -----------------------------------------------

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

				# -- Permission delegation -----------------------------------------

				def can_read?(path) = @permissions.can_read?(path)
				def can_write?(path) = @permissions.can_write?(path)
				def can_execute?(command) = @permissions.can_execute?(command)

				# -- File operations -----------------------------------------------

				def read_file(relative_path)
					raise RuntimeError, "Read access denied: #{relative_path}" unless can_read?(relative_path)

					full_path = File.join(@root_path, relative_path)
					raise RuntimeError, "File not found: #{relative_path}" unless File.exist?(full_path)

					File.read(full_path)
				end

				def write_file(relative_path, content)
					raise RuntimeError, "Write access denied: #{relative_path}" unless can_write?(relative_path)

					full_path = File.join(@root_path, relative_path)
					FileUtils.mkdir_p(File.dirname(full_path))
					File.write(full_path, content)

					publish_file_event('workspace.file_written', relative_path, size: content.length)
				end

				def delete_file(relative_path)
					raise RuntimeError, "Write access denied: #{relative_path}" unless can_write?(relative_path)

					full_path = File.join(@root_path, relative_path)
					raise RuntimeError, "File not found: #{relative_path}" unless File.exist?(full_path)

					File.delete(full_path)
					publish_file_event('workspace.file_deleted', relative_path)
					true
				end

				def list_files(relative_path = '.')
					full_path = File.join(@root_path, relative_path)
					return [] unless Dir.exist?(full_path)

					Dir.entries(full_path).reject { |f| f.start_with?('.') }
				end

				def file_exists?(relative_path)
					File.exist?(File.join(@root_path, relative_path))
				end

				# -- Snapshot ---------------------------------------------------------

				def snapshot
					{
						root_path: @root_path,
						box_name: @box_name,
						permissions: @permissions.to_h,
						resource_limits: @resource_limits,
						created_at: @created_at,
						stats: { file_count: count_files, created_at: @created_at }
					}
				end

				alias to_h snapshot

				private

				# Subclasses may override this to provide task-specific behaviour.
				# Default implementation is a no-op returning an empty result hash.
				def run_workspace(_env)
					{}
				end

				def count_files
					Dir.glob(File.join(@root_path, '**', '*')).count { |f| File.file?(f) }
				rescue
					0
				end

				def publish_file_event(event_name, path, extra = {})
					return unless defined?(Blackbox::EventBus)

					Blackbox::EventBus.publish(event_name, extra.merge(box_name: @box_name, path: path))
				rescue
					nil
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
