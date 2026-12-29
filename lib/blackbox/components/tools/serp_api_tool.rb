module Blackbox
	module Components
		module Tools
			class SerpApiTool < BaseTool

				description "Search the web with Google and return relevant links"

				arguments do
				  required(:query).filled(:string).description('The search query to submit to Google')
				  optional(:num_results).filled(:integer).description('The number of search results to return. Default is 10.')
				end

				def initialize
				  @api_key = ENV['SERP_API_KEY'] || '92ab3300a3bfccb209b4e069d1393fc45a371edf5dba833e7d14870954f16aab'
				end

				def call(query:, num_results: 10)
				  begin
				    # Ensure num_results is a valid integer
				    num_results = [num_results.to_i, 1].max

				    # Execute the search
				    perform_search(query, num_results)
				  rescue => e
				    log_execution({query: query, num_results: num_results}, nil, e)
				    "Error performing search: #{e.message}"
				  end
				end

				private

				# Perform the actual search operation
				def perform_search(query, num_results)
				  # Using SerpApi
				  params = {
				    q: query,
				    num: num_results,
				    api_key: @api_key
				  }

				  client = GoogleSearchResults.new(params)
				  search_results = client.get_hash

				  # Extract URLs from search results
				  links = extract_links(search_results, num_results)

				  # Format the results as a string with numbered list
				  formatted_results = "Search results for: #{query}\n\n"

				  if links.empty?
				    formatted_results += "No results found."
				  else
				    links.each_with_index do |link, index|
				      formatted_results += "#{index + 1}. #{link}\n"
				    end
				  end

				  formatted_results
				end

				# Extract links from search results hash
				def extract_links(results, limit)
				  links = []

				  # SerpApi returns organic results in results["organic_results"]
				  if results && results["organic_results"]
				    results["organic_results"].each_with_index do |result, index|
				      break if index >= limit
				      links << result["link"] if result["link"]
				    end
				  end

				  links
				end

				# Alternative implementation for when SerpApi is not available
				def perform_mock_search(query, num_results)
				  Rails.logger.warn("Using mock search results - no actual web search performed")

				  # Return some sample link format
				  links = ["https://example.com/search?q=#{query}"] * num_results

				  formatted_results = "Search results for: #{query} (MOCK RESULTS)\n\n"
				  links.each_with_index do |link, index|
				    formatted_results += "#{index + 1}. #{link}\n"
				  end

				  formatted_results
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
