# frozen_string_literal: true

module Blackbox
  module Views
    module Components
      class RunControls < Phlex::HTML
        def initialize(plugin_identifier:, label: 'Game', event_pattern: nil)
          @plugin_identifier = plugin_identifier
          @label = label
          @event_pattern = event_pattern || "#{plugin_identifier}.**"
        end

        def view_template
          div(class: 'space-y-4',
              data: { controller: 'plugin-run',
                      "plugin-run-plugin-value": @plugin_identifier }) do
            start_card
            runs_list
          end
        end

        private

        def start_card
          div(class: 'card card-bordered bg-base-100 shadow-lg') do
            div(class: 'card-body') do
              h2(class: 'card-title') { "Active #{@label.pluralize}" }
              div(class: 'flex items-center gap-4') do
                button(class: 'btn btn-primary btn-sm',
                       data: { action: 'plugin-run#start' }) do
                  plain "Start New #{@label}"
                end
                span(class: 'loading loading-spinner loading-sm hidden',
                     data: { "plugin-run-target": 'spinner' })
                span(class: 'text-sm text-base-content/50',
                     data: { "plugin-run-target": 'status' })
              end
            end
          end
        end

        def runs_list
          div(class: 'card card-bordered bg-base-100 shadow-lg') do
            div(class: 'card-body') do
              h2(class: 'card-title') { 'Recent Runs' }
              div(class: 'space-y-2',
                  data: { "plugin-run-target": 'runs' }) do
                existing_runs
              end
            end
          end
        end

        def existing_runs
          runs = Blackbox::PluginRunner.runs_for(@plugin_identifier)
          if runs.empty?
            p(class: 'text-base-content/40 text-sm') { 'No runs yet. Click Start to begin.' }
          else
            runs.first(10).each { |run| run_row(run) }
          end
        end

        def run_row(run)
          div(class: 'flex items-center justify-between py-2 border-b border-base-content/5') do
            div(class: 'flex items-center gap-3') do
              status_badge(run.status)
              a(href: "#{Blackbox::MOUNT_PATH}/plugins/#{@plugin_identifier}/runs/#{run.id}",
                class: 'link link-hover font-mono text-sm') { run.id }
            end
            div(class: 'flex items-center gap-2 text-sm text-base-content/50') do
              span { run.started_at.strftime('%H:%M:%S') } if run.started_at
              span(class: 'badge badge-sm badge-ghost') { "#{run.events.length} events" } if run.events.any?
              stop_link(run) if run.status == :running
            end
          end
        end

        def status_badge(status)
          classes = case status
                    when :running then 'badge badge-sm badge-primary'
                    when :completed then 'badge badge-sm badge-success'
                    when :failed then 'badge badge-sm badge-error'
                    when :stopped then 'badge badge-sm badge-warning'
                    else 'badge badge-sm badge-ghost'
                    end
          span(class: classes) { status.to_s.humanize }
        end

        def stop_link(run)
          button(class: 'btn btn-ghost btn-xs text-error',
                 data: { action: 'plugin-run#stop',
                         "plugin-run-run-id-value": run.id }) { 'Stop' }
        end
      end
    end
  end
end
