module Blackbox
	module Components
		module Tools
			class Crawler

				attr_reader :client,:urls, :content

				def self.extended(base)
				  @client = Mechanize.new  
				  @urls = [] 
				  tools_prompt = <<~PROMPT
				  You have been given the following tools to assist in your research:
				  -PageScraper 
				  -SiteCrawler 
				  -CodebaseExplorer
				  -NotebookReader

				  You can call contextualize_tools(*tool_names) to provide context and usage for any of these tools 
				  You can call available_actions to list the available function calls as well
				  PROMPT
				  puts tools_prompt
				end 

				def contextualize_tools(*tool_names)
				  tool_names.each do |tool|
				    cls = (Object.const_get(tool))
				    context << cls.description 
				  end 
				  return context 
				end

				def available_actions
				  # scrape page
				  # map_site 
				  # crawl site
				  # explore codebase
				  # read jupyter notebook
				end 
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
