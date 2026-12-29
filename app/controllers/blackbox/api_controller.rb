# frozen_string_literal: true

module Blackbox
  class APIController < ApplicationController
    layout false
    skip_forgery_protection

    before_action :set_default_format

    def health
      render json: {
        status: "ok",
        version: Blackbox::VERSION,
        wired: defined?(Blackbox::Wired) && Blackbox::Wired.active?,
        vent: defined?(::Vent),
        plugins: Blackbox::PluginSystem.registry.all.length
      }
    end

    def plugins
      plugins = Blackbox::PluginSystem.registry.all.map do |defn|
        {
          identifier: defn.identifier,
          name: defn.name,
          version: defn.version,
          description: defn.description,
          category: defn.category,
          enabled: Blackbox::PluginSystem.registry.enabled?(defn.identifier),
          dashboard: defn.dashboard?,
          entry_points: defn.entry_points
        }
      end
      render json: { plugins: plugins }
    end

    def plugin
      defn = Blackbox::PluginSystem.registry.find(params[:id])
      return render json: { error: "Not found" }, status: :not_found unless defn

      render json: {
        identifier: defn.identifier,
        name: defn.name,
        version: defn.version,
        description: defn.description,
        category: defn.category,
        enabled: Blackbox::PluginSystem.registry.enabled?(defn.identifier),
        dashboard: defn.dashboard?,
        dashboard_config: defn.dashboard_config,
        entry_points: defn.entry_points
      }
    end

    def toggle_plugin
      defn = Blackbox::PluginSystem.registry.find(params[:id])
      return render json: { error: "Not found" }, status: :not_found unless defn

      record = Blackbox::Plugin.find_by(identifier: defn.identifier)
      if record
        record.update!(enabled: !record.enabled)
        render json: { identifier: defn.identifier, enabled: record.enabled }
      else
        render json: { error: "Plugin record not found" }, status: :not_found
      end
    end

    def run_plugin
      defn = Blackbox::PluginSystem.registry.find(params[:id])
      return render json: { error: "Not found" }, status: :not_found unless defn

      params_hash = {}
      if params[:config].present?
        params_hash = params[:config].to_unsafe_h
      end

      begin
        run = Blackbox::PluginRunner.run(params[:id], params_hash)
        render json: { run: run.to_h }
      rescue => e
        render json: { error: e.message }, status: :unprocessable_entity
      end
    end

    def stop_run
      run = Blackbox::PluginRunner.stop(params[:run_id])
      return render json: { error: "Run not found" }, status: :not_found unless run

      render json: { run: run.to_h }
    end

    def plugin_runs
      runs = Blackbox::PluginRunner.runs_for(params[:id])
      render json: { runs: runs.map(&:to_h) }
    end

    def run_detail
      run = Blackbox::PluginRunner.find(params[:run_id])
      return render json: { error: "Run not found" }, status: :not_found unless run

      render json: { run: run.to_h }
    end

    def run_events
      run = Blackbox::PluginRunner.find(params[:run_id])
      return render json: { error: "Run not found" }, status: :not_found unless run

      limit = (params[:limit] || 100).to_i
      events = run.recent_events(limit).map do |e|
        {
          id: e[:id],
          name: e[:name],
          data: e[:data],
          timestamp: e[:timestamp]
        }
      end
      render json: { run_id: run.id, status: run.status.to_s, events: events }
    end

    def agents
      agents = if defined?(Blackbox::Agent::Registry)
        registry = Blackbox::Agent::Registry.new
        registry.all.map(&:to_h)
      else
        []
      end
      render json: { agents: agents }
    end

    def agent
      render json: { error: "Agent not found" }, status: :not_found
    end

    def sessions
      sessions = Blackbox::Conx.active.recent.map do |conx|
        {
          id: conx.id,
          name: conx.name,
          type: conx.type,
          status: conx.status,
          message_count: conx.message_count,
          created_at: conx.created_at
        }
      end
      render json: { sessions: sessions }
    end

    def session
      conx = Blackbox::Conx.find_by(id: params[:id])
      return render json: { error: "Not found" }, status: :not_found unless conx

      messages = conx.msgs.active.order(:created_at).map do |msg|
        {
          id: msg.id,
          role: msg.role,
          content: msg.content,
          type: msg.type,
          created_at: msg.created_at
        }
      end
      render json: { session: { id: conx.id, name: conx.name, type: conx.type }, messages: messages }
    end

    def events
      events = Blackbox::Event.active.recent(100).map do |e|
        {
          id: e.id,
          type: e.type,
          action: e.action,
          actor_id: e.actor_id,
          occurred_at: e.occurred_at,
          data: e.data
        }
      end
      render json: { events: events }
    end

    def inferences
      records = Blackbox::Inference.recent(100)
      render json: {
        inferences: records.map { |i|
          {
            id: i.id,
            provider: i.provider,
            model: i.model,
            status: i.status,
            input_tokens: i.input_tokens,
            output_tokens: i.output_tokens,
            total_tokens: i.total_tokens,
            cost: i.cost.to_f,
            latency_ms: i.latency_ms,
            created_at: i.created_at
          }
        },
        summary: {
          total: Blackbox::Inference.count,
          total_cost: Blackbox::Inference.total_cost.to_f,
          total_tokens: Blackbox::Inference.total_tokens,
          error_rate: Blackbox::Inference.error_rate,
          avg_latency: Blackbox::Inference.avg_latency,
          by_provider: Blackbox::Inference.by_provider_breakdown.transform_values(&:to_f),
          by_model: Blackbox::Inference.by_model_breakdown.transform_values(&:to_f)
        }
      }
    end

    private

    def set_default_format
      request.format = :json unless params[:format]
    end
  end
end
