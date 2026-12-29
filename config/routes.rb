# frozen_string_literal: true

Blackbox::Engine.routes.draw do
  # Load plugin routes before the main routes
  if defined?(Blackbox::PluginSystem)
    Blackbox::PluginSystem.registry.all.to_a.each do |plugin|
      routes_path = plugin.root_path&.join('config', 'routes.rb')
      next unless routes_path&.exist?

      instance_eval(routes_path.read, routes_path.to_s)
    end
  end

  get '/assets/css/blackbox.css', to: 'assets#css'
  get '/assets/js/*path', to: 'assets#js', constraints: { path: %r{[\w/-]+} }
  get '/assets/images/*path', to: 'assets#image', constraints: { path: %r{[\w/\-.]+} }
  get '/favicon.ico', to: 'assets#favicon'
  get '/plugins/:plugin_id', to: 'plugin_dashboards#show'
  post '/hitl/:interaction_id/:decision', to: 'hitl#resolve'
  get '/hitl/pending', to: 'hitl#pending'

  # Phase 6: Advanced Views
  get '/sessions', to: 'sessions#index'
  get '/sessions/:id', to: 'sessions#show'
  get '/agents', to: 'agents#index'
  get '/workspace', to: 'workspace#index'
  get '/analytics', to: 'analytics#index'

  # Phase 6: JSON API
  get '/api/health', to: 'api#health'
  get '/api/plugins', to: 'api#plugins'
  get '/api/plugins/:id', to: 'api#plugin'
  patch '/api/plugins/:id/toggle', to: 'api#toggle_plugin'
  get '/api/agents', to: 'api#agents'
  get '/api/agents/:id', to: 'api#agent'
  get '/api/sessions', to: 'api#sessions'
  get '/api/sessions/:id', to: 'api#session'
  get '/api/events', to: 'api#events'
  get '/api/inferences', to: 'api#inferences'

  # Plugin Runner API
  post '/api/plugins/:id/run', to: 'api#run_plugin'
  get '/api/plugins/:id/runs', to: 'api#plugin_runs'
  get '/api/runs/:run_id', to: 'api#run_detail'
  get '/api/runs/:run_id/events', to: 'api#run_events'
  post '/api/runs/:run_id/stop', to: 'api#stop_run'

  # Plugin Run transcript view
  get '/plugins/:plugin_id/runs/:run_id', to: 'plugin_runs#show'

  get '/', to: 'dashboard#index'
end
