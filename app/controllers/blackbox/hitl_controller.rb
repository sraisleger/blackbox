# frozen_string_literal: true

module Blackbox
  class HITLController < ApplicationController
    layout false
    skip_forgery_protection

    # POST /hitl/:interaction_id/:decision
    def resolve
      interaction_id = params[:interaction_id]
      decision = params[:decision].to_sym
      payload = params[:payload]&.permit! || {}

      resolved = Blackbox::HITL::Manager.instance.resolve(
        interaction_id,
        decision: decision,
        payload: payload.to_h
      )

      if resolved
        render json: { status: 'resolved', interaction_id: interaction_id, decision: decision }
      else
        render json: { status: 'not_found', interaction_id: interaction_id }, status: :not_found
      end
    end

    # GET /hitl/pending
    def pending
      requests = Blackbox::HITL::Manager.instance.pending_requests
      render json: { pending: requests }
    end
  end
end
