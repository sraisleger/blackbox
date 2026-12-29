# frozen_string_literal: true

module Blackbox
  class EventChannel < ActionCable::Channel::Base
    def subscribed
      pattern = params[:pattern] || "*"
      stream_from "blackbox:events:#{pattern}"
    end

    def unsubscribed
      # Cleanup if needed
    end
  end
end
