require_relative 'assets'

module Llminull
  module Rooms
    ALL = {
      archival_antechamber: {
        id: 'archival_antechamber',
        title: 'The Archival Antechamber',
        bg_image: Llminull::Assets.room_for('archival_antechamber'),
        hooks: [
          {
            id: 'brass_plaque',
            label: 'Inspect Brass Plaque',
            interaction: :modal,
            llm_context: "The player just read a heavily tarnished brass plaque. It uses obscure, ancient terminology regarding the afterlife, referring to this place as a 'memorial time-capsule' for forgotten memories. Generate a thought about how none of the player's memories feel real anymore.",
            modal: { image: "#{Blackbox::MOUNT_PATH}/assets/images/llminull/plaque_closeup.svg", title: 'Brass Plaque', description: "The text is worn nearly smooth. You can barely make out the words 'memorial time-capsule' and 'forgotten memories' etched into the metal." }
          },
          {
            id: 'terminal_ledger',
            label: 'Check Terminal Ledger',
            interaction: :text,
            llm_context: 'The player looked at the computer screen. It is just a blinking cursor on a black background. Generate a thought expressing deep frustration about waiting for an appointment that was never scheduled.'
          }
        ]
      },
      audiology_clinic: {
        id: 'audiology_clinic',
        title: 'The Audiology Clinic',
        bg_image: Llminull::Assets.room_for('audiology_clinic'),
        hooks: [
          {
            id: 'reel_to_reel',
            label: 'Play Reel-to-Reel Tape',
            interaction: :modal,
            llm_context: "The player hit play on an old tape machine. It plays a suffocatingly slow, heavy instrumental drone — like a second-line funeral march stripped of all its melody, leaving only a massive, rhythmic sub-bass throb. Generate a thought about how the bassline feels like it is syncing with the player's heartbeat, and it is making them incredibly anxious.",
            modal: { image: "#{Blackbox::MOUNT_PATH}/assets/images/llminull/reel_closeup.svg", title: 'Reel-to-Reel Tape', description: 'The reels spin at an impossibly slow speed. The sound that comes out is less music and more the feeling of being underground.' }
          },
          {
            id: 'acoustic_foam',
            label: 'Inspect Acoustic Foam',
            interaction: :text,
            llm_context: 'The player touched the wall. The foam crumbles into black dust instantly. Generate a thought about how fragile the physical world feels right now.'
          }
        ]
      },
      fabrication_lab: {
        id: 'fabrication_lab',
        title: 'The Fabrication Lab',
        bg_image: Llminull::Assets.room_for('fabrication_lab'),
        hooks: [
          {
            id: 'fabricator',
            label: 'Look Inside Fabricator',
            interaction: :modal,
            llm_context: 'The player looked inside the machine. It is endlessly, silently printing the exact same geometric puzzle piece, over and over, letting them fall into a massive pile on the floor. Generate a thought questioning if the player is just another copy being printed out by this place.',
            modal: { image: "#{Blackbox::MOUNT_PATH}/assets/images/llminull/fabricator_closeup.svg", title: 'Mechanical Fabricator', description: "The machine doesn't acknowledge your presence. It just prints. The same piece. Over and over. The pile reaches the ceiling." }
          }
        ]
      }
    }.freeze

    def self.find(room_id)
      ALL[room_id.to_sym]
    end

    def self.find_hook(room_id, hook_id)
      room = find(room_id)
      return nil unless room

      room[:hooks].find { |h| h[:id] == hook_id }
    end
  end
end
