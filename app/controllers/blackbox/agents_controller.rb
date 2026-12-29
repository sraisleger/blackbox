# frozen_string_literal: true

module Blackbox
  class AgentsController < ApplicationController
    layout false

    def index
      @version = Blackbox::VERSION
      agents = collect_agents

      view = Blackbox::Views::AgentsView.new(
        agents: agents,
        version: @version
      )

      html = Blackbox::Views::ApplicationLayout.new(
        title: "Agents — Blackbox",
        view: view
      ).call

      render html: html.html_safe
    end

    private

    def collect_agents
      agents = []

      # Get registered agent types from AgentPlugin concern
      if defined?(::AgentPlugin)
        ::AgentPlugin.all_types.each do |key|
          agents << {
            name: ::AgentPlugin.label_for(key) || key,
            class_name: key,
            category: "plugin",
            icon: ::AgentPlugin.icon_for(key) || "fa-solid fa-robot",
            description: ::AgentPlugin.description_for(key),
            state: "registered",
            source: "plugin"
          }
        end
      end

      # Engine-level agent infrastructure
      if defined?(Blackbox::Agent::Orchestrator)
        agents << {
          name: "Default Orchestrator",
          class_name: "Blackbox::Agent::Orchestrator",
          category: "orchestrator",
          icon: "fa-solid fa-network-wired",
          description: "Workflow orchestration engine",
          state: "available",
          source: "engine"
        }
      end

      if defined?(Blackbox::Agent::Registry)
        agents << {
          name: "Agent Registry",
          class_name: "Blackbox::Agent::Registry",
          category: "registry",
          icon: "fa-solid fa-list-check",
          description: "Thread-safe agent instance registry",
          state: "available",
          source: "engine"
        }
      end

      if defined?(Blackbox::Actor::Registry)
        agents << {
          name: "Actor Registry",
          class_name: "Blackbox::Actor::Registry",
          category: "registry",
          icon: "fa-solid fa-masks-theater",
          description: "Actor model adapter registry",
          state: "available",
          source: "engine"
        }
      end

      agents
    end
  end
end
