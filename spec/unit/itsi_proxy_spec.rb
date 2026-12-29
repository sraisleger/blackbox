
require 'spec_helper'
require 'blackbox/itsi'
require 'rack'

RSpec.describe Itsi do
	let(:server) { Itsi::Server.new }
	
	before do
		Itsi.server = server
	end

	describe 'DSL' do
		it 'supports mount alias' do
			mount '/test' do
				endpoint { 'ok' }
			end
			
			expect(server.locations['/test']).to be_a(Itsi::LocationContext)
		end
		
		it 'supports rack app definition' do
			mount '/rack' do
				rack do
					app_file 'config.ru'
				end
			end
			
			ctx = server.locations['/rack']
			expect(ctx.type).to eq(:rack)
		end
		
		it 'supports proxy definition' do
			mount '/proxy' do
				proxy do
					upstream 'http://localhost:3000'
				end
			end
			
			ctx = server.locations['/proxy']
			expect(ctx.type).to eq(:proxy)
			expect(ctx.proxy_target).to eq('http://localhost:3000')
		end
	end
	
	describe 'Request Handling' do
		it 'handles endpoint requests' do
			mount '/api' do
				endpoint { |req| [200, {}, ['API']] }
			end
			
			status, _, body = server.handle_request(:get, '/api')
			expect(status).to eq(200)
			expect(body).to eq(['API'])
		end
		
		it 'handles rack requests (mocked)' do
			# Mock Rack app
			mock_app = ->(env) { [200, {}, ['Rack App']] }
			
			mount '/app' do
				rack {} 
			end
			
			# Inject mock app
			ctx = server.locations['/app']
			ctx.instance_variable_set(:@rack_app, mock_app)
			
			status, _, body = server.handle_request(:get, '/app')
			expect(status).to eq(200)
			expect(body).to eq(['Rack App'])
		end
		
		it 'returns 502 for proxy requests (not implemented)' do
			mount '/service' do
				proxy { upstream 'http://backend' }
			end
			
			status, _, body = server.handle_request(:get, '/service')
			expect(status).to eq(502)
			expect(body.first).to include('not implemented')
		end
	end
end
