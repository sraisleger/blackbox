module Blackbox
	module Work
		module Interfaces
			class Memory < Blackbox::Work::Interfaces::Interface


				def write(key, value)
				  return false unless active?
				  @memory.write(key, value)
				  publish_event(:memory_written, { key: key })
				  true
				end

				def read(key)
				  return nil unless active?
				  @memory.read(key)
				end

				def clear(key)
				  return false unless active?
				  @memory.clear(key)
				  publish_event(:memory_cleared, { key: key })
				  true
				end

				protected

				def setup
				  @memory = create_memory_store
				end

				private

				def create_memory_store
				  case @config[:type]
				  when :scratchpad
				    ScratchpadStore.new(@agent)
				  when :service_directory
				    ServiceDirectoryStore.new(@workspace)
				  else
				    raise "Unknown memory type: #{@config[:type]}"
				  end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
