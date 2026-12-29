# frozen_string_literal: true

module Blackbox
  class LlminullController < ApplicationController
    layout false
    skip_forgery_protection

    # GET /api/plugins/llminull/rooms/:room_id
    # Returns RoomView HTML for htmx swap into #main-viewport
    def room
      room_data = Llminull::Rooms.find(params[:room_id])
      return head :not_found unless room_data

      # Publish room entered event
      Llminull::GameEvents.publish_room_entered(room_data[:id])

      # Embed hook data for modal interactions as a JSON script tag
      hooks_json = build_hooks_json(room_data)

      view = Llminull::RoomView.new(room_data: room_data)
      html = view.call

      # Append hook data script tag
      html += hooks_json

      render html: html.html_safe
    end

    # GET /api/plugins/llminull/hallway
    # Returns HallwayView HTML for htmx swap back from room
    def hallway
      Llminull::GameEvents.publish_room_exited('room')
      view = Llminull::HallwayView.new
      render html: view.call.html_safe
    end

    # POST /api/plugins/llminull/hooks/:hook_id
    # Processes hook interaction — publishes event for narrator, returns empty response
    def inspect_hook
      hook_id = params[:hook_id]
      room_id = params[:room_id]

      hook = Llminull::Rooms.find_hook(room_id, hook_id)
      return head :not_found unless hook

      interaction = hook[:interaction] || :text

      Llminull::GameEvents.publish_hook_inspected(room_id, hook_id, interaction.to_s)

      # If there's an active run, forward to the exploration loop
      forward_to_run(hook_id, room_id, hook) if active_run?

      head :ok
    end

    # POST /api/plugins/llminull/input
    # Receives player chat input and forwards to active run
    def player_input
      text = params[:text]
      return head :bad_request unless text.present?

      if active_run?
        run = current_run
        if run&.interaction&.respond_to?(:handle_player_input)
          result = run.interaction.handle_player_input(text)
          Llminull::GameEvents.publish_strategy_judged(text, result&.dig(:positive) || false,
                                                       result&.dig(:response) || '')
        end
      else
        # No active run — publish the input event for any listener
        Blackbox::EventBus.publish('llminull.player_input', { text: text })
      end

      head :ok
    end

    private

    def build_hooks_json(room_data)
      hooks_map = {}
      room_data[:hooks].each do |hook|
        next unless hook[:interaction] == :modal && hook[:modal]

        hooks_map[hook[:id]] = hook[:modal]
      end

      return '' if hooks_map.empty?

      room_id = room_data[:id]
      json = JSON.generate(hooks_map)
      nonce = request.content_security_policy_nonce
      "<script nonce=\"#{nonce}\">window.LLMINULL_HOOKS = window.LLMINULL_HOOKS || {}; window.LLMINULL_HOOKS['#{room_id}'] = #{json};</script>".html_safe
    end

    def active_run?
      llminull_runs.any?
    end

    def current_run
      llminull_runs.first
    end

    def llminull_runs
      @llminull_runs ||= Blackbox::PluginRunner.runs_for('llminull').select { |r| r.status == :running }
    end

    def forward_to_run(hook_id, room_id, hook)
      run = current_run
      return unless run&.interaction&.respond_to?(:handle_hook_interaction)

      # Inject hook context into the interaction
      run.interaction.handle_hook_interaction(hook_id)
    end
  end
end
