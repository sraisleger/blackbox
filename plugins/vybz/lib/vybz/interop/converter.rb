require 'ruby2js'
require 'json'

module Vybz
  module Interop
    class Converter
      class << self
        def to_js(obj)
          case obj
          when Core::Session
            convert_session(obj)
          when Core::Track
            convert_track(obj)
          when Core::PatternString
            convert_pattern(obj)
          when Core::RhythmString
            convert_rhythm(obj)
          when Techniques::Base
            obj.to_js
          else
            raise ArgumentError, "Unsupported type for JS conversion: #{obj.class}"
          end
        end

        def from_js(js_obj)
          data = js_obj.is_a?(String) ? JSON.parse(js_obj) : js_obj
          
          case data['type']
          when 'Session'
            convert_js_session(data)
          when 'Track'
            convert_js_track(data)
          when 'Pattern'
            convert_js_pattern(data)
          else
            technique = convert_js_technique(data)
            return technique if technique
            raise ArgumentError, "Unsupported JS type for conversion: #{data['type']}"
          end
        end

        private

        def convert_session(session)
          {
            type: 'Session',
            name: session.name,
            bpm: session.bpm,
            timeSignature: session.time_signature,
            tracks: convert_tracks_to_js(session.tracks),
            markers: session.instance_variable_get(:@markers) || []
          }.to_json
        end

        def convert_track(track)
          {
            type: 'Track',
            name: track.name,
            gainDb: track.gain_db,
            pan: track.pan,
            muted: track.muted?,
            soloed: track.soloed?,
            plugins: track.plugins.map { |p| convert_plugin(p) },
            events: track.events
          }.to_json
        end

        def convert_pattern(pattern)
          {
            type: 'Pattern',
            pattern: pattern.instance_variable_get(:@pattern),
            duration: pattern.duration
          }.to_json
        end

        def convert_rhythm(rhythm)
          {
            type: 'Rhythm',
            pattern: rhythm.pattern,
            length: rhythm.length
          }.to_json
        end

        def convert_plugin(plugin)
          plugin.to_js
        end

        def convert_tracks_to_js(tracks)
          tracks.transform_values { |track| JSON.parse(convert_track(track)) }
        end

        def convert_js_session(data)
          session = Core::Session.new(
            name: data['name'],
            bpm: data['bpm'],
            time_signature: data['timeSignature']
          )

          data['tracks']&.each do |name, track_data|
            track = session.create_track(name)
            track.set_gain(track_data['gainDb']) if track_data['gainDb']
            track.set_pan(track_data['pan']) if track_data['pan']
            track.toggle_mute if track_data['muted'] && !track.muted?
            track.toggle_solo if track_data['soloed'] && !track.soloed?
            
            track_data['plugins']&.each do |plugin_data|
              track.add_plugin(convert_js_technique(plugin_data))
            end
            
            track_data['events']&.each do |event|
              track.add_event(event['time'], event['data'])
            end
          end

          data['markers']&.each do |marker|
            session.add_marker(marker['name'], marker['time'])
          end

          session
        end

        def convert_js_track(data)
          track = Core::Track.new(name: data['name'])
          track.set_gain(data['gainDb']) if data['gainDb']
          track.set_pan(data['pan']) if data['pan']
          track.toggle_mute if data['muted'] && !track.muted?
          track.toggle_solo if data['soloed'] && !track.soloed?
          
          data['plugins']&.each do |plugin_data|
            track.add_plugin(convert_js_technique(plugin_data))
          end
          
          data['events']&.each do |event|
            track.add_event(event['time'], event['data'])
          end
          
          track
        end

        def convert_js_pattern(data)
          Core::PatternString.new(data['pattern'], data['rhythm'])
        end

        def convert_js_technique(data)
          return nil unless data && data['type']
          klass_name = "Vybz::Techniques::#{data['type']}"
          klass = Object.const_get(klass_name) rescue nil
          return nil unless klass
          klass.from_js(data)
        end
      end
    end
  end
end
