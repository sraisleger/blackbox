# frozen_string_literal: true

module Blackbox
  module Views
    class WorkspaceView < Phlex::HTML
      def initialize(tree:, version:)
        @tree = tree
        @version = version
      end

      def view_template
        div(class: "space-y-6") do
          div(class: "space-y-1") do
            h1(class: "text-2xl font-bold text-primary") { "Workspace File Browser" }
            p(class: "text-base-content/60") { "Engine directory structure and file metadata" }
          end

          div(class: "card card-bordered bg-base-100 shadow-lg") do
            div(class: "card-body") do
              h2(class: "card-title") { @tree[:path] }
              div(class: "tree tree-lines") do
                ul(class: "space-y-1") do
                  render_node(@tree, 0)
                end
              end
            end
          end
        end
      end

      private

      def render_node(node, depth)
        li(class: "tree-entry") do
          if node[:type] == "dir"
            details(class: "collapse collapse-arrow bg-base-200/50") do
              summary(class: "collapse-title text-sm font-medium cursor-pointer py-2 min-h-0") do
                span(class: "flex items-center gap-2") do
                  i(class: "fa-solid fa-folder text-warning") {}
                  span { node[:name] }
                end
              end
              div(class: "collapse-content") do
                if node[:children].any?
                  ul(class: "space-y-1 ml-4") do
                    node[:children].each { |child| render_node(child, depth + 1) }
                  end
                else
                  p(class: "text-sm text-base-content/30 py-2") { "(empty)" }
                end
              end
            end
          else
            span(class: "flex items-center gap-2 py-1 text-sm") do
              i(class: "fa-solid fa-file text-base-content/40") {}
              span { node[:name] }
              if node[:size]
                span(class: "text-xs text-base-content/30 ml-auto") { format_size(node[:size]) }
              end
            end
          end
        end
      end

      def format_size(bytes)
        return "—" unless bytes
        if bytes < 1024
          "#{bytes} B"
        elsif bytes < 1024 * 1024
          "#{(bytes / 1024.0).round(1)} KB"
        else
          "#{(bytes / (1024.0 * 1024)).round(1)} MB"
        end
      end
    end
  end
end
