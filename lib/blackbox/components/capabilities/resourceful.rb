module Blackbox
	module Components
		module Capabilities
			module Resourceful


				def self.description
				  "This capability  is used for adding agent resource management capabilities"
				end 

				def self.included(base)
				  puts "#{base} now has resourceful capabilities. You can now add_resource(key, value), get_resource(key), has_resource?(key), and remove_resource(key)."
				end 

				def is_resourceful?
				  true
				end

				def resource_types 
				  # list all known resource types      
				end 

				def account_for_resources
				  #utilize a ledger to account for resource usage / consumption 
				end 


				# Resource management
				def request_resource(key, units)
				  resource_manager.request(resource, units, self)
				end 

				def add_resource(key, value)
				  @resources[key] = value
				end

				def get_resource(key)
				  @resources[key]
				end

				def has_resource?(key)
				  @resources.key?(key)
				end

				def remove_resource(key)
				  @resources.delete(key)
				end

				def inventory(query = nil)
				  #list all resource types and qty's
				  @resources
				end 
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
