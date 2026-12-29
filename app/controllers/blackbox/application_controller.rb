# frozen_string_literal: true

module Blackbox
  class ApplicationController < ActionController::Base
    protect_from_forgery with: :exception

    layout false
  end
end
