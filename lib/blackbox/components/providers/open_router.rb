module Blackbox
	module Components
		module Providers
			class OpenRouter < Base

				ENV_KEY = ENV["OPEN_ROUTER_API_KEY"]
				API_BASE_URL = "https://openrouter.ai/api/v1"

				def initialize(model: "openai/gpt-4", api_key: nil, **options)
				  super(model: model, api_key: api_key, **options)
				  @site_url = options[:site_url] || "https://yourapp.com"
				  @site_name = options[:site_name] || "Your App"
				end

				# Not supported directly by OpenRouter - redirects to chat
				def generate(prompt, options = {})
				  chat([{ role: "user", content: prompt }], options)
				end

				# Generate chat completion
				def chat(messages, options = {})
				  response = client.post("/chat/completions", {
				    model: model_name,
				    messages: format_messages(messages),
				    temperature: options[:temperature] || temperature,
				    stream: false,
				    tools: format_tools(options[:tools])
				  }.compact)

				  if response.status == 200
				    parsed_response = JSON.parse(response.body)
				    content = parsed_response.dig("choices", 0, "message", "content")
				    tool_calls = parsed_response.dig("choices", 0, "message", "tool_calls")

				    response_data = {
				      content: content,
				      model: parsed_response["model"],
				      input_tokens: parsed_response.dig("usage", "prompt_tokens"),
				      output_tokens: parsed_response.dig("usage", "completion_tokens"),
				      raw_response: parsed_response
				    }

				    # Add tool calls if present
				    response_data[:tool_calls] = tool_calls if tool_calls

				    format_response(**response_data)
				  else
				    raise ProviderError, "OpenRouter API error: #{response.status} - #{response.body}"
				  end
				end

				# Generate embeddings
				def embeddings(text, options = {})
				  response = client.post("/embeddings", {
				    model: options[:embedding_model] || "openai/text-embedding-3-small",
				    input: text
				  })

				  if response.status == 200
				    parsed_response = JSON.parse(response.body)
				    {
				      embeddings: parsed_response["data"].map { |item| item["embedding"] },
				      model: parsed_response["model"],
				      usage: {
				        input_tokens: parsed_response.dig("usage", "prompt_tokens"),
				        total_tokens: parsed_response.dig("usage", "total_tokens")
				      },
				      raw_response: parsed_response
				    }
				  else
				    raise ProviderError, "OpenRouter API error: #{response.status} - #{response.body}"
				  end
				end

				private

				def client
				  @client ||= Faraday.new(API_BASE_URL) do |f|
				    f.request :json
				    f.response :json
				    f.headers["Authorization"] = "Bearer #{api_key}"
				    f.headers["HTTP-Referer"] = @site_url
				    f.headers["X-Title"] = @site_name
				    f.adapter :net_http
				  end
				end

				def format_messages(messages)
				  messages.map do |message|
				    case message
				    when Hash
				      {
				        role: message[:role] || message["role"],
				        content: message[:content] || message["content"]
				      }
				    else
				      # If it's an object with role and content methods
				      {
				        role: message.respond_to?(:role) ? message.role : "user",
				        content: message.respond_to?(:content) ? message.content : message.to_s
				      }
				    end
				  end
				end

				def format_tools(tools)
				  return nil unless tools&.any?

				  tools.map do |tool|
				    case tool
				    when Hash
				      {
				        type: "function",
				        function: {
				          name: tool[:name] || tool["name"],
				          description: tool[:description] || tool["description"],
				          parameters: tool[:parameters] || tool["parameters"]
				        }
				      }
				    else
				      # If it's an object with appropriate methods
				      {
				        type: "function",
				        function: {
				          name: tool.respond_to?(:name) ? tool.name : "unknown",
				          description: tool.respond_to?(:description) ? tool.description : "",
				          parameters: tool.respond_to?(:parameters) ? tool.parameters : {}
				        }
				      }
				    end
				  end
				end
			end
		end
	end
end

# ────────────────────────────────────────────────────────────────────────────────
