module Blackbox
	module Components
		module Capabilities
			module RolePlay

				include Concerns::Behavioral

				def self.included(base)
				  puts "#{base} now has roleplay capabilities. You can now add_role(role), remove_role(role), has_role?(role), and list_roles."
				end 

				def is_roleplayer?
				  true
				end 

				def apply_role(role)
				  if @roles.any?
				    add_behaviors(role)
				  else
				    becomes(role)
				  end
				  self
				end

				# Role management
				def add_role(role)
				  @roles << role
				  apply_role(role)
				  self
				end

				def primary_role
				  @roles.first
				end

				def remove_role(role)
				  @roles.delete(role)
				  drop_behaviors(role)
				  self
				end

				def has_role?(role)
				  @roles.include?(role)
				end

				def list_available_roles
				  @roles
				end

				def list_roles
				  @roles
				end

				def swap_roles
				  @roles.rotate!
				  self
				end

				def switch_to(role)
				  if has_role?(role)
				    current = primary_role
				    remove_role(current)
				    add_role(role)
				    add_role(current)
				  end
				  self
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
