# frozen_string_literal: true

module Blackbox
  module Views
    class SessionsView < Phlex::HTML
      def initialize(sessions:, version:)
        @sessions = sessions
        @version = version
      end

      def view_template
        div(class: 'space-y-6') do
          div(class: 'space-y-1') do
            h1(class: 'text-2xl font-bold text-primary') { 'Sessions' }
            p(class: 'text-base-content/60') { 'Conversation sessions and message threads' }
          end

          if @sessions.any?
            div(class: 'card card-bordered bg-base-100 shadow-lg') do
              div(class: 'card-body') do
                h2(class: 'card-title') { 'Active Sessions' }
                div(class: 'overflow-x-auto') do
                  table(class: 'table table-zebra') do
                    thead do
                      tr do
                        th { 'Name' }
                        th { 'Type' }
                        th { 'Status' }
                        th { 'Messages' }
                        th { 'Created' }
                        th { '' }
                      end
                    end
                    tbody do
                      @sessions.each { |s| session_row(s) }
                    end
                  end
                end
              end
            end
          else
            empty_state
          end
        end
      end

      private

      def session_row(s)
        tr do
          td { s.name || s.id }
          td(class: 'font-mono text-sm') { s.type || '—' }
          td do
            span(class: "badge badge-sm #{s.status == 'active' ? 'badge-success' : 'badge-ghost'}") do
              s.status || 'unknown'
            end
          end
          td { s.message_count.to_s }
          td(class: 'text-sm text-base-content/50') { s.created_at&.strftime('%Y-%m-%d %H:%M') || '—' }
          td do
            a(href: "#{Blackbox::MOUNT_PATH}/sessions/#{s.id}", class: 'link link-primary text-sm') { 'Open →' }
          end
        end
      end

      def empty_state
        div(class: 'card card-bordered bg-base-100 shadow-lg') do
          div(class: 'card-body items-center text-center') do
            h2(class: 'card-title') { 'No Active Sessions' }
            p(class: 'text-base-content/50') { 'Sessions are created when agents boot with a workspace.' }
          end
        end
      end
    end
  end
end
