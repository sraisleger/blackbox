# frozen_string_literal: true

module Blackbox
  module Views
    class ApplicationLayout < Phlex::HTML
      def initialize(title: 'Blackbox Engine', view: nil, current_plugin: nil, full_bleed: false)
        @title = title
        @view = view
        @current_plugin = current_plugin
        @full_bleed = full_bleed || current_plugin.present?
      end

      def view_template
        doctype
        html(data_theme: 'dark', lang: 'en', class: 'h-full bg-black') do
          head do
            meta(charset: 'utf-8')
            meta(name: 'viewport', content: 'width=device-width, initial-scale=1')
            meta(name: 'blackbox-mount-path', content: Blackbox::MOUNT_PATH)
            title { @title }
            link(rel: 'stylesheet', href: 'https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css')
            link(rel: 'stylesheet', href: "#{Blackbox::MOUNT_PATH}/assets/css/blackbox.css")
            script(src: 'https://cdn.jsdelivr.net/npm/htmx.org@2.0.4/dist/htmx.min.js', defer: true)
            script(src: "#{Blackbox::MOUNT_PATH}/assets/js/application", defer: true)
          end
          body(class: 'h-full w-full overflow-hidden bg-base-200 text-base-content antialiased') do
            div(class: 'flex h-screen w-screen overflow-hidden') do
              render Components::Sidebar.new(current_plugin: @current_plugin)
              main_class = @full_bleed ? 'flex-1 h-full overflow-hidden flex flex-col p-0' : 'flex-1 h-full overflow-y-auto p-6'
              main(class: main_class) do
                render @view if @view
              end
            end
            div(class: 'fixed bottom-0 right-0 p-4 space-y-2 w-96 z-50',
                data: { controller: 'hitl-queue', "hitl-queue-target": 'container' }) do
            end
          end
        end
      end
    end
  end
end
