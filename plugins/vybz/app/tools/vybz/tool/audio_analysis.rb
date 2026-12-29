module Vybz
  module Tool
    class AudioAnalysis < Blackbox::Tool::BaseTool
      name 'audio_analysis'
      description 'Analyze audio file for BPM, beat grid, fills, and waveform data'
      parameter :file_path, type: 'string', description: 'Path to audio file', required: true
      parameter :detailed, type: 'boolean', description: 'Return detailed analysis', required: false

      def self.execute(file_path:, detailed: false)
        url = ENV.fetch('BEAT_ANALYZER_URL', 'http://127.0.0.1:8000')
        response = Faraday.post("#{url}/analyze",
          JSON.generate({ file_path: File.expand_path(file_path) }),
          "Content-Type" => "application/json")
        JSON.parse(response.body, symbolize_names: true)
      rescue Faraday::ConnectionFailed
        { error: "Beat analyzer sidecar not available at #{url}" }
      rescue => e
        { error: e.message }
      end
    end
  end
end
