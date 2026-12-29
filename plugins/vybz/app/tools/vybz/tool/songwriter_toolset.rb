module Vybz
  module Tool
    class SongwriterToolset < Blackbox::Tool::BaseTool
      name 'songwriter_toolset'
      description 'Music theory tools: chord progressions, scales, key analysis'
      parameter :operation, type: 'string', description: 'Operation: chords, scale, key, progression', required: true
      parameter :key, type: 'string', description: 'Musical key (e.g. C, Am)', required: false
      parameter :scale, type: 'string', description: 'Scale name (major, minor, etc.)', required: false
      parameter :genre, type: 'string', description: 'Genre for progression suggestions', required: false

      PROGRESSIONS = {
        'pop' => %w[I V vi IV],
        'rock' => %w[I IV V I],
        'jazz' => %w[ii V I vi],
        'blues' => %w[I7 IV7 V7 I7],
        'folk' => %w[I IV I V],
        'country' => %w[I IV I V I],
        'rnb' => %w[ii V I iii],
        'edm' => %w[vi IV I V],
        'metal' => %w[i VI III VII],
        'punk' => %w[I V I V]
      }.freeze

      KEY_INTERVALS = {
        'C' => 0, 'C#' => 1, 'Db' => 1, 'D' => 2, 'D#' => 3, 'Eb' => 3,
        'E' => 4, 'F' => 5, 'F#' => 6, 'Gb' => 6, 'G' => 7, 'G#' => 8,
        'Ab' => 8, 'A' => 9, 'A#' => 10, 'Bb' => 10, 'B' => 11
      }.freeze

      MAJOR_DEGREES = [0, 2, 4, 5, 7, 9, 11].freeze
      MINOR_DEGREES = [0, 2, 3, 5, 7, 8, 10].freeze
      NOTE_NAMES = %w[C C# D D# E F F# G G# A A# B].freeze

      def self.execute(operation:, key: nil, scale: nil, genre: nil)
        case operation.to_s
        when 'chords'
          chords_for_key(key, scale)
        when 'progression'
          progression_for_genre(key, genre)
        else
          { error: "Unknown operation: #{operation}" }
        end
      rescue => e
        { error: e.message }
      end

      def self.chords_for_key(key, scale_name)
        return { error: "Key required" } unless key
        scale_name ||= 'major'
        is_minor = key.end_with?('m') || scale_name == 'minor'
        root = key.gsub(/m$/, '')
        interval = KEY_INTERVALS[root] || 0
        degrees = is_minor ? MINOR_DEGREES : MAJOR_DEGREES
        notes = degrees.map { |d| NOTE_NAMES[(interval + d) % 12] }
        {
          key: key,
          scale: scale_name,
          notes: notes,
          triads: notes.map { |n| n + (is_minor ? 'm' : '') }
        }
      end

      def self.progression_for_genre(key, genre)
        return { error: "Key and genre required" } unless key && genre
        numerals = PROGRESSIONS[genre.to_s.downcase] || PROGRESSIONS['pop']
        is_minor = key.end_with?('m')
        root = key.gsub(/m$/, '')
        interval = KEY_INTERVALS[root] || 0
        degrees = is_minor ? MINOR_DEGREES : MAJOR_DEGREES

        chords = numerals.map do |numeral|
          degree_idx = roman_to_index(numeral)
          if degree_idx && degree_idx < degrees.size
            semitones = degrees[degree_idx]
            note = NOTE_NAMES[(interval + semitones) % 12]
            suffix = numeral.match?(/[iv]/) && !numeral.end_with?('7') ? 'm' : ''
            { degree: numeral, chord: note + suffix }
          else
            { degree: numeral, chord: nil }
          end
        end

        { key: key, genre: genre, progression: chords }
      end

      def self.roman_to_index(numeral)
        clean = numeral.gsub(/7$/, '')
        map = { 'I' => 0, 'i' => 0, 'II' => 1, 'ii' => 1, 'III' => 2, 'iii' => 2,
                'IV' => 3, 'iv' => 3, 'V' => 4, 'v' => 4, 'VI' => 5, 'vi' => 5,
                'VII' => 6, 'vii' => 6 }
        map[clean]
      end
    end
  end
end
