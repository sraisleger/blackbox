# frozen_string_literal: true

module Blackbox
  module Views
    class NotFoundView < Phlex::HTML
      def initialize(message: 'Not found')
        @message = message
      end

      def view_template
        div(class: 'flex items-center justify-center min-h-[50vh]') do
          div(class: 'text-center space-y-4') do
            h1(class: 'text-4xl font-bold text-error') { '404' }
            p(class: 'text-base-content/60') { @message }
            a(href: "#{Blackbox::MOUNT_PATH}/", class: 'btn btn-primary') { 'Back to Dashboard' }
          end
        end
      end
    end
  end
end
