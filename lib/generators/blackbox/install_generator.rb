# frozen_string_literal: true

require "rails/generators"
require "rails/generators/base"

module Blackbox
  module Generators
    class InstallGenerator < ::Rails::Generators::Base
      source_root File.expand_path("../templates", __dir__)

      desc "Installs the Blackbox engine into the host application"

      def add_mount_route
        route "mount Blackbox::Engine, at: '/blackbox'"
      end

      def update_content_security_policy
        csp_file = "config/initializers/content_security_policy.rb"
        return unless File.exist?(csp_file)

        content = File.read(csp_file)

        if content.include?("cdn.jsdelivr.net")
          say "CSP already allows cdn.jsdelivr.net — skipping", :green
          return
        end

        # Add cdn.jsdelivr.net to script_src and style_src
        content.gsub!(
          /policy\.script_src\s+:self,\s*"https:\/\/cdn\.jsdelivr\.net"/,
          'policy.script_src :self, "https://cdn.jsdelivr.net"'
        )

        # If script_src doesn't have jsdelivr yet, add it
        unless content.match?(/script_src.*cdn\.jsdelivr\.net/)
          content.gsub!(
            /(policy\.script_src[^\n]+)/,
            '\1, "https://cdn.jsdelivr.net"'
          )
        end

        # If style_src doesn't have jsdelivr yet, add it
        unless content.match?(/style_src.*cdn\.jsdelivr\.net/)
          content.gsub!(
            /(policy\.style_src[^\n]+)/,
            '\1, "https://cdn.jsdelivr.net"'
          )
        end

        File.write(csp_file, content)
        say "Updated CSP to allow cdn.jsdelivr.net for scripts and styles", :green
      end

      def copy_initializer
        template "blackbox_initializer.rb", "config/initializers/blackbox.rb"
      end

      def install_migrations
        rake "blackbox:install:migrations"
      end

      def run_migrations
        rake "db:migrate"
      end

      def print_post_install
        say ""
        say "Blackbox engine installed successfully!", :green
        say ""
        say "Next steps:"
        say "  1. Restart your Rails server"
        say "  2. Visit http://localhost:3006/blackbox/ for the dashboard"
        say "  3. Visit http://localhost:3006/blackbox/plugins/llminull for the LLMINULL plugin"
        say ""
        say "If you use a different port (e.g. bin/dev uses 3003), adjust the URLs accordingly."
      end
    end
  end
end
