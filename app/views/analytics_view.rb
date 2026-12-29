# frozen_string_literal: true

module Blackbox
  module Views
    class AnalyticsView < Phlex::HTML
      def initialize(stats:, version:)
        @stats = stats
        @version = version
      end

      def view_template
        div(class: "space-y-6",
            data: {
              controller: "analytics",
              "analytics-data-value": @stats.to_json
            }) do
          div(class: "space-y-1") do
            h1(class: "text-2xl font-bold text-primary") { "Analytics Dashboard" }
            p(class: "text-base-content/60") { "Token usage, cost breakdown, latency, and error rates" }
          end

          stat_cards

          div(class: "grid grid-cols-1 lg:grid-cols-2 gap-4") do
            chart_card("cost-by-provider", "Cost by Provider", "doughnut")
            chart_card("cost-by-model", "Cost by Model", "bar")
            chart_card("latency-over-time", "Latency (ms) — Recent", "line")
            chart_card("tokens-over-time", "Tokens — Recent", "bar")
          end

          recent_inferences_table
        end
      end

      private

      def stat_cards
        div(class: "grid grid-cols-2 md:grid-cols-4 gap-4") do
          stat_card("Total Inferences", @stats[:total].to_s, "fa-solid fa-brain", "text-primary")
          stat_card("Total Cost", "$#{sprintf('%.4f', @stats[:total_cost] || 0)}", "fa-solid fa-dollar-sign", "text-success")
          stat_card("Total Tokens", fmt_num(@stats[:total_tokens] || 0), "fa-solid fa-microchip", "text-info")
          stat_card("Error Rate", "#{@stats[:error_rate] || 0}%", "fa-solid fa-triangle-exclamation", "text-error")
        end
      end

      def stat_card(label, value, icon, color)
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body items-center text-center") do
            i(class: "#{icon} text-3xl #{color}") {}
            h2(class: "card-title text-2xl") { value }
            p(class: "text-sm text-base-content/50") { label }
          end
        end
      end

      def chart_card(id, title, chart_type)
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            h2(class: "card-title text-lg") { title }
            canvas(
              id: id,
              class: "w-full h-64",
              data: {
                "analytics-target": "chart",
                "chart-type": chart_type,
                "chart-id": id
              }
            ) {}
          end
        end
      end

      def recent_inferences_table
        div(class: "card card-bordered bg-base-100 shadow-lg") do
          div(class: "card-body") do
            h2(class: "card-title") { "Recent Inferences" }
            div(class: "overflow-x-auto") do
              table(class: "table table-zebra table-sm") do
                thead do
                  tr do
                    th { "Provider" }
                    th { "Model" }
                    th { "Status" }
                    th(class: "text-right") { "Tokens" }
                    th(class: "text-right") { "Cost" }
                    th(class: "text-right") { "Latency" }
                    th { "Time" }
                  end
                end
                tbody do
                  if @stats[:recent]&.any?
                    @stats[:recent].each { |r| inference_row(r) }
                  else
                    tr do
                      td(colspan: 7, class: "text-center text-base-content/40 py-4") { "No inference records" }
                    end
                  end
                end
              end
            end
          end
        end
      end

      def inference_row(r)
        tr do
          td(class: "font-mono text-xs") { r[:provider] || "—" }
          td(class: "font-mono text-xs") { r[:model] || "—" }
          td do
            status = r[:status] || "unknown"
            badge = status == "success" ? "badge-success" : "badge-error"
            span(class: "badge badge-sm #{badge}") { status }
          end
          td(class: "text-right font-mono text-xs") { fmt_num(r[:tokens] || 0) }
          td(class: "text-right font-mono text-xs") { "$#{sprintf('%.6f', r[:cost] || 0)}" }
          td(class: "text-right font-mono text-xs") { "#{r[:latency] || 0}ms" }
          td(class: "text-xs text-base-content/40") { r[:created_at]&.to_time&.strftime("%H:%M:%S") || "—" }
        end
      end

      def fmt_num(n)
        n.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
      end
    end
  end
end
