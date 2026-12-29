module Blackbox
	module Work
		module Spaces
			module Container
				class MinimalPod

					attr_reader :name, :containers, :volumes, :refs

					def initialize(name)
						@name = name
						@containers = {}
						@volumes = []
						@refs = []
					end

					def create_container(name, **opts)
						@containers[name] = { name: name, status: :created }.merge(opts)
					end

					def start_container(name)
						c = @containers[name]
						c[:status] = :running if c
					end

					def stop_container(name)
						c = @containers[name]
						c[:status] = :stopped if c
					end

					def cleanup
						@containers.clear
					end

					def attach_vol(vol)
						@volumes << vol
					end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
