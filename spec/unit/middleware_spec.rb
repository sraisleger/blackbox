# Blackbox Middleware DSL Specs
# Date: 2026-02-10

require 'spec_helper'

RSpec.describe Blackbox::Middleware do
	let(:dsl) { Blackbox::Middleware::DSL }

	describe Blackbox::Middleware::Layer do
		it 'creates a named layer with a block' do
			layer = dsl.layer(:upcase) { |env| env.merge(name: env[:name].upcase) }

			expect(layer.name).to eq(:upcase)
			result = layer.call({ name: 'scott' })
			expect(result[:name]).to eq('SCOTT')
		end

		it 'raises without callable or block' do
			expect { Blackbox::Middleware::Layer.new(:broken) }.to raise_error(ArgumentError)
		end
	end

	describe 'sequential composition (>>)' do
		it 'feeds output of first layer into second' do
			add_greeting = dsl.layer(:greet) { |env| env.merge(greeting: "Hello #{env[:name]}") }
			upcase_greeting = dsl.layer(:upcase) { |env| env.merge(greeting: env[:greeting].upcase) }

			pipeline = add_greeting >> upcase_greeting
			result = pipeline.call({ name: 'Scott' })

			expect(result[:greeting]).to eq('HELLO SCOTT')
		end

		it 'composes three or more layers' do
			a = dsl.layer(:a) { |env| env.merge(steps: (env[:steps] || []) + [:a]) }
			b = dsl.layer(:b) { |env| env.merge(steps: (env[:steps] || []) + [:b]) }
			c = dsl.layer(:c) { |env| env.merge(steps: (env[:steps] || []) + [:c]) }

			pipeline = a >> b >> c
			result = pipeline.call({})

			expect(result[:steps]).to eq([:a, :b, :c])
		end

		it 'tracks layer names' do
			a = dsl.layer(:auth) { |env| env }
			b = dsl.layer(:rate_limit) { |env| env }

			pipeline = a >> b
			expect(pipeline.layer_names).to eq([:auth, :rate_limit])
		end
	end

	describe 'fallback composition (|)' do
		it 'uses primary when it succeeds' do
			primary = dsl.layer(:primary) { |env| env.merge(source: :primary) }
			fallback = dsl.layer(:fallback) { |env| env.merge(source: :fallback) }

			composed = primary | fallback
			result = composed.call({})

			expect(result[:source]).to eq(:primary)
		end

		it 'uses fallback when primary raises' do
			primary = dsl.layer(:primary) { |_env| raise 'boom' }
			fallback = dsl.layer(:fallback) { |env| env.merge(source: :fallback) }

			composed = primary | fallback
			result = composed.call({})

			expect(result[:source]).to eq(:fallback)
		end

		it 'passes the error info to fallback' do
			primary = dsl.layer(:primary) { |_env| raise 'connection refused' }
			fallback = dsl.layer(:fallback) { |env| env }

			composed = primary | fallback
			result = composed.call({})

			expect(result[:_fallback_error]).to eq('connection refused')
		end

		it 'chains multiple fallbacks' do
			a = dsl.layer(:cache) { |_env| raise 'cache miss' }
			b = dsl.layer(:db) { |_env| raise 'db timeout' }
			c = dsl.layer(:api) { |env| env.merge(source: :api) }

			chain = a | b | c
			result = chain.call({})

			expect(result[:source]).to eq(:api)
		end
	end

	describe 'conditional composition (&)' do
		it 'executes layer when condition is true' do
			admin_action = dsl.layer(:admin) { |env| env.merge(admin_ran: true) }
			is_admin = ->(env) { env[:role] == :admin }

			guarded = admin_action & is_admin
			result = guarded.call({ role: :admin })

			expect(result[:admin_ran]).to eq(true)
		end

		it 'passes through when condition is false' do
			admin_action = dsl.layer(:admin) { |env| env.merge(admin_ran: true) }
			is_admin = ->(env) { env[:role] == :admin }

			guarded = admin_action & is_admin
			result = guarded.call({ role: :user })

			expect(result[:admin_ran]).to be_nil
			expect(result[:role]).to eq(:user)
		end
	end

	describe Blackbox::Middleware::ParallelLayer do
		it 'runs layers concurrently and merges hash results' do
			fetch_user = dsl.layer(:user) { |env| { user: "User #{env[:id]}" } }
			fetch_orders = dsl.layer(:orders) { |env| { orders: ["Order #{env[:id]}"] } }

			parallel = dsl.parallel(fetch_user, fetch_orders, name: :fetch_all)
			result = parallel.call({ id: 42 })

			expect(result[:user]).to eq('User 42')
			expect(result[:orders]).to eq(['Order 42'])
		end

		it 'returns array for non-hash results' do
			double_it = dsl.layer(:double) { |env| env[:value] * 2 }
			triple_it = dsl.layer(:triple) { |env| env[:value] * 3 }

			parallel = dsl.parallel(double_it, triple_it)
			result = parallel.call({ value: 5 })

			expect(result).to contain_exactly(10, 15)
		end
	end

	describe 'retry_layer' do
		it 'retries the specified number of times' do
			attempts = 0
			flaky = dsl.layer(:flaky) do |env|
				attempts += 1
				raise 'fail' if attempts < 3
				env.merge(success: true)
			end

			retried = dsl.retry_layer(flaky, times: 5)
			result = retried.call({})

			expect(result[:success]).to eq(true)
			expect(attempts).to eq(3)
		end

		it 'raises after exhausting retries' do
			always_fail = dsl.layer(:bad) { |_env| raise 'permanent failure' }
			retried = dsl.retry_layer(always_fail, times: 3)

			expect { retried.call({}) }.to raise_error(RuntimeError, 'permanent failure')
		end
	end

	describe Blackbox::Middleware::Stack do
		it 'composes layers in declaration order' do
			stack = dsl.stack(:test_stack) do
				layer(:add_timestamp) { |env| env.merge(timestamp: '2026-02-10') }
				layer(:add_version) { |env| env.merge(version: '1.0') }
			end

			result = stack.call({})
			expect(result[:timestamp]).to eq('2026-02-10')
			expect(result[:version]).to eq('1.0')
		end

		it 'matches patterns and applies additional layers' do
			auth = Blackbox::Middleware::Layer.new(:auth) { |env| env.merge(authed: true) }

			stack = dsl.stack(:api) do
				layer(:base) { |env| env.merge(base: true) }

				on '/api' do
					use auth
				end
			end

			api_result = stack.call({ path: '/api/users' })
			expect(api_result[:base]).to eq(true)
			expect(api_result[:authed]).to eq(true)

			public_result = stack.call({ path: '/public/page' })
			expect(public_result[:base]).to eq(true)
			expect(public_result[:authed]).to be_nil
		end

		it 'supports regex pattern matching' do
			rate_limit = Blackbox::Middleware::Layer.new(:rate_limit) { |env| env.merge(rate_limited: true) }

			stack = dsl.stack do
				on(/^\/api\/v\d+/) do
					use rate_limit
				end
			end

			expect(stack.call({ path: '/api/v1/users' })[:rate_limited]).to eq(true)
			expect(stack.call({ path: '/api/v2/orders' })[:rate_limited]).to eq(true)
			expect(stack.call({ path: '/public' })[:rate_limited]).to be_nil
		end
	end

	describe 'real-world composition patterns' do
		it 'builds an API middleware pipeline' do
			# Simulate middleware you'd see in a real gateway
			logging = dsl.layer(:logging) { |env| env.merge(logged: true, log_time: Time.now) }
			auth = dsl.layer(:auth) { |env| env.merge(user: 'scott', authed: true) }
			rate_limit = dsl.layer(:rate_limit) { |env| env.merge(rate_checked: true) }
			cache_hit = dsl.layer(:cache) { |_env| raise 'cache miss' }
			db_fetch = dsl.layer(:db) { |env| env.merge(data: { id: env[:id], name: 'Test' }) }
			serialize = dsl.layer(:serialize) { |env| env.merge(json: env[:data].to_s) }

			# The full pipeline:
			# log >> auth >> rate_limit >> (cache | db) >> serialize
			pipeline = logging >> auth >> rate_limit >> (cache_hit | db_fetch) >> serialize
			result = pipeline.call({ id: 1 })

			expect(result[:logged]).to eq(true)
			expect(result[:authed]).to eq(true)
			expect(result[:rate_checked]).to eq(true)
			expect(result[:data][:name]).to eq('Test')
			expect(result[:json]).to include('Test')
		end

		it 'conditionally applies rate limiting to non-premium users' do
			rate_limit = dsl.layer(:rate_limit) { |env| env.merge(rate_limited: true) }
			is_not_premium = ->(env) { !env[:premium] }

			guarded_rate = rate_limit & is_not_premium
			pipeline = dsl.layer(:setup) { |env| env } >> guarded_rate

			free_result = pipeline.call({ premium: false })
			expect(free_result[:rate_limited]).to eq(true)

			premium_result = pipeline.call({ premium: true })
			expect(premium_result[:rate_limited]).to be_nil
		end

		it 'builds cascading fallback chains' do
			l1_cache = dsl.layer(:l1_cache) { |_env| raise 'l1 miss' }
			l2_cache = dsl.layer(:l2_cache) { |_env| raise 'l2 miss' }
			database = dsl.layer(:database) { |env| env.merge(source: :database, data: 'from db') }

			chain = l1_cache | l2_cache | database
			result = chain.call({})

			expect(result[:source]).to eq(:database)
			expect(result[:data]).to eq('from db')
		end
	end
end
