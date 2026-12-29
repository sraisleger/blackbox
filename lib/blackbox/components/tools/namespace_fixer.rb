module Blackbox
	module Components
		module Tools

			$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
			require 'sublayer'
			require_relative '../agents/sublayer_agent'

			CHAINGANG_ROOT = File.expand_path('..', __dir__)

			puts "Starting namespace reorganization for Chaingang project..."
			puts "Root directory: #{CHAINGANG_ROOT}"

			agent = Agents::SublayerAgent.new(root_folder_path: CHAINGANG_ROOT)

			puts "\nAnalyzing current structure..."
			current_structure = agent.send(:analyze_structure, CHAINGANG_ROOT)
			puts "\nCurrent namespaces:"
			current_structure.each do |name, info|
			  puts "#{name}:"
			  pp info
			end

			puts "\nChecking Rails naming conventions..."
			is_valid = agent.send(:check_rails_naming_convention, current_structure)
			puts "Current structure valid? #{is_valid}"

			if !is_valid
			  puts "\nGenerating corrected namespaces..."
			  corrected = agent.send(:generate_corrected_namespaces, CHAINGANG_ROOT)
			  puts "\nProposed changes:"
			  pp corrected

			  puts "\nWould you like to proceed with these changes? (y/n)"
			  if ARGV[0] == '--auto' || (response = gets&.chomp&.downcase) == 'y'
			    puts "\nApplying changes..."
			    agent.send(:update_namespaces, corrected)

			    puts "\nVerifying final structure..."
			    final_structure = agent.send(:analyze_structure, CHAINGANG_ROOT)
			    puts "\nFinal namespaces:"
			    final_structure.each do |name, info|
			      puts "#{name}:"
			      pp info
			    end

			    puts "\nNamespace reorganization complete!"
			  else
			    puts "\nOperation cancelled. No changes were made."
			  end
			else
			  puts "\nNo changes needed - current structure follows Rails conventions."
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
