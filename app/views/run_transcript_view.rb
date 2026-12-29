# frozen_string_literal: true

module Blackbox
  module Views
    class RunTranscriptView < Phlex::HTML
      def initialize(run:, definition:, plugin_identifier:)
        @run = run
        @definition = definition
        @plugin_identifier = plugin_identifier
      end

      def view_template
        div(class: 'space-y-6',
            data: { controller: 'run-transcript',
                    "run-transcript-run-id-value": @run.id,
                    "run-transcript-plugin-value": @plugin_identifier }) do
          breadcrumb
          run_header
          run_status_badge
          events_list
        end
      end

      private

      def breadcrumb
        div(class: 'flex items-center gap-2 text-sm text-base-content/50') do
          a(href: "#{Blackbox::MOUNT_PATH}/plugins/#{@plugin_identifier}", class: 'link link-hover') { @definition&.name || @plugin_identifier }
          span { '/' }
          span(class: 'font-mono') { @run.id }
        end
      end

      def run_header
        div(class: 'flex items-center justify-between') do
          div(class: 'space-y-1') do
            h1(class: 'text-2xl font-bold text-primary') { 'Run Transcript' }
            p(class: 'text-base-content/60 font-mono text-sm') { @run.id }
          end
          div(class: 'flex gap-2') do
            stop_button if @run.status == :running
            a(href: "#{Blackbox::MOUNT_PATH}/plugins/#{@plugin_identifier}", class: 'btn btn-ghost btn-sm') { 'Back' }
          end
        end
      end

      def run_status_badge
        div(class: 'flex items-center gap-4') do
          status_badge
          duration_badge
          event_count_badge
        end
      end

      def status_badge
        classes = case @run.status
                  when :running then 'badge badge-primary'
                  when :completed then 'badge badge-success'
                  when :failed then 'badge badge-error'
                  when :stopped then 'badge badge-warning'
                  else 'badge badge-ghost'
                  end
        span(class: classes) { @run.status.to_s.humanize }
      end

      def duration_badge
        return unless @run.duration

        span(class: 'badge badge-outline') { "Duration: #{format_duration(@run.duration)}" }
      end

      def event_count_badge
        span(class: 'badge badge-outline') { "#{@run.events.length} events" }
      end

      def events_list
        div(class: 'card card-bordered bg-base-100 shadow-lg') do
          div(class: 'card-body') do
            h2(class: 'card-title') { 'Event Transcript' }
            div(class: 'space-y-1 max-h-[600px] overflow-y-auto',
                data: { "run-transcript-target": 'list' }) do
              if @run.events.empty?
                p(class: 'text-base-content/40 py-4 text-center') { 'No events captured yet.' }
              else
                @run.events.each { |e| event_line(e) }
              end
            end
          end
        end
      end

      def event_line(event)
        div(class: 'flex items-start gap-2 py-1.5 border-b border-base-content/5') do
          span(class: 'text-xs text-base-content/30 font-mono w-20 shrink-0') do
            event[:timestamp].strftime('%H:%M:%S')
          end
          span(class: 'badge badge-sm badge-outline font-mono shrink-0') do
            event[:name]
          end
          span(class: 'text-sm text-base-content/60 flex-1 break-all') do
            event[:data].inspect.truncate(200)
          end
        end
      end

      def stop_button
        button(class: 'btn btn-error btn-sm',
               data: { action: 'run-transcript#stop' }) { 'Stop Run' }
      end

      def format_duration(seconds)
        if seconds < 60
          "#{seconds.round(1)}s"
        else
          "#{(seconds / 60).floor}m #{(seconds % 60).round}s"
        end
      end
    end
  end
end
