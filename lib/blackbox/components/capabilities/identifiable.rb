module Blackbox
	module Components
		module Capabilities
			module Identifiable

				def self.included(base)
				  base.class_eval do
				    attr_reader :id
				  end
				end

				private

				def file_system_id 
				  self.signature if self.respond_to?(:signature) || nil 
				end 

				def db_id
				  self.id if self.respond_to?(:id) || nil 
				end

				def generate_id
				  return @id = file_system_id if file_system_id
				  @id = SecureRandom.uuid 
				end

				def initialize(*)
				  generate_id
				  super
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
