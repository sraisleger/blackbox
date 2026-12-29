# frozen_string_literal: true

module Blackbox
  class WorkspaceController < ApplicationController
    layout false

    def index
      @version = Blackbox::VERSION
      tree = build_file_tree

      view = Blackbox::Views::WorkspaceView.new(
        tree: tree,
        version: @version
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Workspace — Blackbox",
        view: view
      ).call

      render html: html.html_safe
    end

    private

    def build_file_tree
      root = Blackbox::Engine.root
      build_tree_node(root, root.to_s, 0)
    end

    def build_tree_node(path, display_name, depth)
      return nil if depth > 3
      return nil if skip_path?(path)

      node = {
        name: display_name,
        path: path.relative_path_from(Blackbox::Engine.root).to_s,
        type: path.directory? ? "dir" : "file",
        size: path.directory? ? nil : path.size,
        children: []
      }

      if path.directory? && depth < 3
        path.children.sort_by { |c| [c.directory? ? 0 : 1, c.basename.to_s] }.each do |child|
          next if skip_path?(child)
          child_node = build_tree_node(child, child.basename.to_s, depth + 1)
          node[:children] << child_node if child_node
        end
      end

      node
    end

    def skip_path?(path)
      name = path.basename.to_s
      name.start_with?(".") ||
        name == "node_modules" ||
        name == "tmp" ||
        name == "log" ||
        name == "vendor" ||
        (path.directory? && name == "build")
    end
  end
end
