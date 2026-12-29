# frozen_string_literal: true

require "bundler/setup"

module BlackboxApp
  class Application < Rails::Application
    config.load_defaults Rails::VERSION::STRING.to_f

    config.api_only = false

    config.generators do |g|
      g.test_framework :rspec
      g.assets false
      g.stylesheets false
      g.javascripts false
      g.helper false
    end

    routes.append do
      mount Blackbox::Engine => "/"
    end
  end
end
