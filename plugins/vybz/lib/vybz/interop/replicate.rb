# frozen_string_literal: true

require 'faraday'
require 'json'

module Vybz
  module Interop
    module Replicate
      class Client
        BASE_URL = 'https://api.replicate.com/v1'

        def initialize(api_token: ENV['REPLICATE_API_TOKEN'])
          raise ArgumentError, "Replicate API token is required" unless api_token

          @api_token = api_token
          @conn = Faraday.new(url: BASE_URL) do |f|
            f.headers['Authorization'] = "Bearer #{@api_token}"
            f.headers['Content-Type'] = 'application/json'
            f.headers['User-Agent'] = "VybzAudio/1.0"
            f.adapter Faraday.default_adapter
          end
        end

        # --- Predictions ---

        def create_prediction(version:, input:, webhook: nil, webhook_events_filter: nil, stream: false)
          payload = {
            version: version,
            input: input,
            stream: stream
          }
          payload[:webhook] = webhook if webhook
          payload[:webhook_events_filter] = webhook_events_filter if webhook_events_filter

          post('predictions', payload)
        end
        
        # Create a prediction using an official model (owner/name instead of version ID)
        def create_model_prediction(owner:, name:, input:, webhook: nil, webhook_events_filter: nil, stream: false)
          payload = {
            input: input,
            stream: stream
          }
           payload[:webhook] = webhook if webhook
           payload[:webhook_events_filter] = webhook_events_filter if webhook_events_filter
           
           post("models/#{owner}/#{name}/predictions", payload)
        end

        def get_prediction(id)
          get("predictions/#{id}")
        end

        def cancel_prediction(id)
          post("predictions/#{id}/cancel")
        end

        def list_predictions(cursor: nil)
          params = {}
          params[:cursor] = cursor if cursor
          get('predictions', params)
        end

        # --- Models ---

        def get_model(owner, name)
          get("models/#{owner}/#{name}")
        end

        def list_models(cursor: nil)
          params = {}
          params[:cursor] = cursor if cursor
          get('models', params)
        end

        def create_model(owner:, name:, visibility:, hardware:, description: nil, github_url: nil, paper_url: nil, license_url: nil, cover_image_url: nil)
          payload = {
            owner: owner,
            name: name,
            visibility: visibility,
            hardware: hardware,
            description: description,
            github_url: github_url,
            paper_url: paper_url,
            license_url: license_url,
            cover_image_url: cover_image_url
          }.compact

          post('models', payload)
        end

        def list_model_versions(owner, name)
          get("models/#{owner}/#{name}/versions")
        end

        def get_model_version(owner, name, version_id)
          get("models/#{owner}/#{name}/versions/#{version_id}")
        end

        def list_model_examples(owner, name)
          get("models/#{owner}/#{name}/examples")
        end
        
        # --- Collections ---
        
        def list_collections
          get('collections')
        end
        
        def get_collection(slug)
          get("collections/#{slug}")
        end

        # --- Deployments ---

        def get_deployment(owner, name)
          get("deployments/#{owner}/#{name}")
        end

        def create_deployment(name:, model:, version:, hardware:, min_instances:, max_instances:)
          payload = {
            name: name,
            model: model,
            version: version,
            hardware: hardware,
            min_instances: min_instances,
            max_instances: max_instances
          }
          post('deployments', payload)
        end
        
        def update_deployment(owner, name, hardware: nil, min_instances: nil, max_instances: nil, version: nil)
          payload = {
            hardware: hardware,
            min_instances: min_instances,
            max_instances: max_instances,
            version: version
          }.compact
          patch("deployments/#{owner}/#{name}", payload)
        end

        def create_deployment_prediction(owner, name, input:, webhook: nil, webhook_events_filter: nil, stream: false)
          payload = {
            input: input,
            stream: stream
          }
          payload[:webhook] = webhook if webhook
          payload[:webhook_events_filter] = webhook_events_filter if webhook_events_filter

          post("deployments/#{owner}/#{name}/predictions", payload)
        end
        
        def list_deployments
          get('deployments')
        end

        # --- Trainings ---

        def create_training(owner, name, version_id, destination:, input:, webhook: nil, webhook_events_filter: nil)
          payload = {
            destination: destination,
            input: input
          }
          payload[:webhook] = webhook if webhook
          payload[:webhook_events_filter] = webhook_events_filter if webhook_events_filter

          post("models/#{owner}/#{name}/versions/#{version_id}/trainings", payload)
        end

        def get_training(id)
          get("trainings/#{id}")
        end

        def cancel_training(id)
          post("trainings/#{id}/cancel")
        end

        def list_trainings(cursor: nil)
          params = {}
          params[:cursor] = cursor if cursor
          get('trainings', params)
        end

        # --- Hardware ---

        def list_hardware
          get('hardware')
        end
        
        # --- Account ---
        
        def get_account
          get('account')
        end

        # --- Webhooks ---
        
        def get_default_webhook_secret
          get('webhooks/default/secret')
        end
        
        # --- Search ---
        def search(query)
           get('search', {query: query})
        end

        private

        def get(path, params = {})
          response = @conn.get(path, params)
          handle_response(response)
        end

        def post(path, body = {})
          response = @conn.post(path) do |req|
            req.body = body.to_json unless body.empty?
          end
          handle_response(response)
        end
        
        def patch(path, body = {})
          response = @conn.patch(path) do |req|
            req.body = body.to_json unless body.empty?
          end
          handle_response(response)
        end

        def handle_response(response)
          raise "Replicate API Error: #{response.status} - #{response.body}" unless response.success?

          return true if response.status == 204 # No content
          
          begin
            JSON.parse(response.body, symbolize_names: true)
          rescue JSON::ParserError
            response.body
          end
        end
      end
    end
  end
end
