module Blackbox
	module Components
		module Registry
			class Error < Blackbox::Error; end

			class << self
				def register_autoload_path(category, path)
					autoload_paths[category.to_sym] ||= []
					autoload_paths[category.to_sym] << path
				end

				def load(category, name)
					paths = autoload_paths[category.to_sym]
					return nil unless paths

					paths.each do |base_path|
						candidates = [
							File.join(base_path, "#{name}.rb"),
							File.join(base_path, name.to_s, "#{name}.rb")
						]
						candidates.each do |f|
							require f if File.exist?(f)
						end
					end
				end

				def load_category(category)
					paths = autoload_paths[category.to_sym]
					return unless paths

					paths.each do |base_path|
						Dir.glob(File.join(base_path, "**/*.rb")).each { |f| require f }
					end
				end

				def load_for_workspace(**categories)
					categories.each do |category, names|
					Array(names).each { |name| load(category, name) }
					end
				end

				private

				def autoload_paths
					@autoload_paths ||= {}
				end
			end
		end
	end
end
