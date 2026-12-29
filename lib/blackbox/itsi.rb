# Blackbox implementation of Itsi server
# Real Itsi would provide fiber-scheduled async HTTP server with location-based routing

require 'uri'
require 'rack'

module Itsi
	class Server
		attr_reader :host, :port, :locations

		def initialize
			@host = 'localhost'
			@port = 9000
			@locations = {}
			@fiber_scheduler = false
		end

		def bind(address)
			uri = URI(address)
			@host = uri.host
			@port = uri.port
		end

		def fiber_scheduler!
			@fiber_scheduler = true
			# In real Itsi, this would activate the fiber scheduler
			Fiber.set_scheduler(Async::Scheduler.new) if defined?(Async::Scheduler)
		end

		def location(path, &block)
			location_context = LocationContext.new(path)
			location_context.instance_eval(&block)
			@locations[path] = location_context
		end
		alias_method :mount, :location

		def start
			puts "🚀 Itsi server starting on #{@host}:#{@port}"
			puts "   Fiber scheduler: #{@fiber_scheduler ? 'enabled' : 'disabled'}"
			puts "   Locations:"
			@locations.each do |path, ctx|
				puts "     - #{path} (#{ctx.type})"
			end
			puts "\n✅ Server ready (blackbox mode - not actually listening)"
		end

		def handle_request(method, path, body = nil)
			# Simple matching
			location = @locations.find { |p, _| path.start_with?(p) }&.last
			return [404, {}, ['Not Found']] unless location

			request = Request.new(method, path, body)
			location.handle(request)
		end
	end

	class LocationContext
		attr_reader :path, :endpoint_proc, :rack_app, :proxy_target, :type

		def initialize(path)
			@path = path
			@type = :unknown
		end

		def endpoint(proc = nil, &block)
			@type = :endpoint
			@endpoint_proc = proc || block
		end

		def rack(&block)
			@type = :rack
			@rack_config = RackConfig.new
			@rack_config.instance_eval(&block) if block_given?
			@rack_app = @rack_config.build_app
		end

		def proxy(&block)
			@type = :proxy
			@proxy_config = ProxyConfig.new
			@proxy_config.instance_eval(&block) if block_given?
			@proxy_target = @proxy_config.upstream_url
		end

		def stream_from(event_pattern)
			@type = :stream
			@stream_pattern = event_pattern
		end
		
		def handle(request)
			case @type
			when :endpoint
				@endpoint_proc.call(request)
			when :rack
				env = request.to_rack_env
				@rack_app.call(env)
			when :proxy
				[502, {}, ["Proxy to #{@proxy_target} not implemented in blackbox mode"]]
			else
				[404, {}, ['Not Found']]
			end
		end
	end

	class RackConfig
		attr_reader :app_path
		
		def app_file(path)
			@app_path = path
		end
		
		# Allow other DSL methods but ignore them for now
		def method_missing(m, *args, &block)
			# ignore
		end
		
		def build_app
			return nil unless @app_path
			
			full_path = File.expand_path(@app_path)
			unless File.exist?(full_path)
				puts "⚠️ Warning: Rack app file not found: #{full_path}"
				return ->(env) { [500, {}, ["Rack app not found"]] }
			end
			
			app, _options = Rack::Builder.parse_file(full_path)
			app
		end
	end
	
	class ProxyConfig
		attr_reader :upstream_url
		
		def upstream(url)
			@upstream_url = url
		end
		
		# Allow other DSL methods but ignore them for now
		def method_missing(m, *args, &block)
			# ignore
		end
	end

	class Request
		attr_reader :method, :path, :body, :params

		def initialize(method, path, body = nil)
			@method = method
			@path = path
			@body = body
			@params = {}
		end
		
		def to_rack_env
			{
				'REQUEST_METHOD' => @method.to_s.upcase,
				'PATH_INFO' => @path,
				'rack.input' => StringIO.new(@body || ''),
				'rack.version' => Rack::VERSION,
				'rack.errors' => $stderr,
				'rack.multithread' => false,
				'rack.multiprocess' => false,
				'rack.run_once' => false,
				'rack.url_scheme' => 'http',
				'video_chunks' => [] # For video streaming test
			}
		end
	end

	class << self
		attr_accessor :server

		def configure(&block)
			@server ||= Server.new
			@server.instance_eval(&block)
		end

		def start
			raise "No server configured" unless @server
			@server.start
		end
	end
end

# DSL for Itsi.rb configuration file
def bind(address)
	Itsi.configure { bind(address) }
end

def fiber_scheduler!
	Itsi.configure { fiber_scheduler! }
end


def location(path, &block)
	Itsi.configure { location(path, &block) }
end

def mount(path, &block)
	Itsi.configure { mount(path, &block) }
end
