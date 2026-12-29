# frozen_string_literal: true

module Blackbox
  module Views
    class AgentsView < Phlex::HTML
      def initialize(agents:, version:)
        @agents = agents
        @version = version
      end

      def view_template
        div(class: 'space-y-6') do
          div(class: 'space-y-1') do
            h1(class: 'text-2xl font-bold text-primary') { 'Agent Status' }
            p(class: 'text-base-content/60') { 'Registered agent types and runtime status' }
          end

          if @agents.any?
            div(class: 'grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4') do
              @agents.each { |agent| agent_card(agent) }
            end
          else
            empty_state
          end
        end
      end

      private

      def agent_card(agent)
        div(class: 'card card-bordered bg-base-100 shadow-lg') do
          div(class: 'card-body') do
            div(class: 'flex items-center gap-3') do
              div(class: 'avatar avatar-placeholder') do
                div(class: 'bg-neutral text-neutral-content rounded-full w-12') do
                  i(class: agent[:icon] || 'fa-solid fa-robot') {}
                end
              end
              div do
                h2(class: 'card-title text-lg') { agent[:name] }
                p(class: 'text-sm text-base-content/50 font-mono') { agent[:class_name] }
              end
            end

            p(class: 'text-sm text-base-content/70 mt-2') { agent[:description] } if agent[:description]

            div(class: 'card-actions justify-end mt-3') do
              span(class: 'badge badge-sm badge-outline') { agent[:category] || 'agent' }
              span(class: 'badge badge-sm badge-success') { agent[:state] || 'available' }
              span(class: 'badge badge-sm badge-ghost') { agent[:source] || 'engine' }
            end
          end
        end
      end

      def empty_state
        div(class: 'card card-bordered bg-base-100 shadow-lg') do
          div(class: 'card-body items-center text-center') do
            h2(class: 'card-title') { 'No Agents Registered' }
            p(class: 'text-base-content/50') do
              'Agents are registered when plugins define agent types and workspaces boot them.'
            end
          end
        end
      end
    end
  end
end
