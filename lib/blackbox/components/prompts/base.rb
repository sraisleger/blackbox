module Blackbox
	module Components
		module Prompts
			module AI
				class Prompt

					include Props
					property :type #openai, gpt4all, etc 
					property :name 
					property :template 
					property :content
					property :input_variables, accepts: Array

					def build_template(name, **params, &block)
						Template.new(name: name, **params, &block)
					end 

					def self.render_fst(template, adj = "neutral")
						template.format(adjective: adj) 
					end 

					def prompt(**params)
							Langchain::Prompt::PromptTemplate.new(prompt(adjective: "funny", content: "chickens"))
					end 

					def self.call

					end 

					def self.example 
						prompt(adjective: "funny", content: "chickens")
					end 
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
