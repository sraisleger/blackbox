module Vybz
  module Interaction
    class ProductionSession
      attr_reader :prompt, :result, :events

      def initialize(params = {})
        @params = params
        @prompt = params[:prompt] || params["prompt"] || "Start a production session"
        @events = []
        @result = nil
      end

      def run!
        Blackbox::EventBus.publish("vybz.session.started", {
          params: @params,
          prompt: @prompt
        })

        producer = Vybz::Agent::Producer.new
        @result = producer.process(@prompt, @params)

        Blackbox::EventBus.publish("vybz.session.completed", {
          result: @result
        })

        @result
      rescue => e
        Blackbox::EventBus.publish("vybz.session.failed", {
          error: e.message
        })
        @result = { status: :failed, error: e.message }
        @result
      end

      def call(pipeline_context = {})
        run!
        [:ok, { result: @result }, pipeline_context]
      end

      def play!
        run!
      end
    end
  end
end
