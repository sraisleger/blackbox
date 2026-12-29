module Blackbox
  module VaultRace
    class FloorPlan
      attr_reader :starting_room_id, :rooms, :puzzles, :clues, :items

      def initialize(starting_room_id:, rooms:, puzzles:, clues:, items: [])
        @starting_room_id = starting_room_id
        @rooms = rooms
        @puzzles = puzzles
        @clues = clues
        @items = items
      end

      def build_rooms
        @rooms.transform_values(&:dup)
      end

      def build_puzzles
        @puzzles.transform_values(&:dup)
      end

      def build_clues
        @clues.transform_values(&:dup)
      end

      def room_ids
        @rooms.keys
      end

      def self.default_vault
        rooms = {
          entrance: Room.new(
            id: :entrance,
            name: "Entrance Hall",
            objects: [
              { id: 'welcome_sign', name: 'Welcome Sign', inspectable: true, clue_id: 'clue_01' },
              { id: 'coat_rack', name: 'Coat Rack', inspectable: true, clue_id: nil },
              { id: 'loose_bricks', name: 'Loose Bricks', inspectable: true, clue_id: 'clue_02' }
            ],
            exits: [
              { direction: :north, target_room_id: :corridor, locked_by_puzzle_id: nil },
              { direction: :east, target_room_id: :storage, locked_by_puzzle_id: :side_door_lock }
            ],
            puzzle_ids: [:side_door_lock]
          ),
          corridor: Room.new(
            id: :corridor,
            name: "Corridor",
            objects: [
              { id: 'painting', name: 'Oil Painting', inspectable: true, clue_id: 'clue_03' },
              { id: 'floor_tiles', name: 'Loose Floor Tiles', inspectable: true, clue_id: nil }
            ],
            exits: [
              { direction: :south, target_room_id: :entrance, locked_by_puzzle_id: nil },
              { direction: :north, target_room_id: :library, locked_by_puzzle_id: nil },
              { direction: :west, target_room_id: :vault, locked_by_puzzle_id: :final_vault_door }
            ],
            puzzle_ids: [:final_vault_door]
          ),
          storage: Room.new(
            id: :storage,
            name: "Storage Room",
            objects: [
              { id: 'shelf', name: 'Metal Shelf', inspectable: true, clue_id: 'clue_04' },
              { id: 'crate', name: 'Wooden Crate', inspectable: true, clue_id: 'clue_05' },
              { id: 'barrel', name: 'Oil Barrel', inspectable: true, clue_id: nil }
            ],
            exits: [
              { direction: :west, target_room_id: :entrance, locked_by_puzzle_id: nil }
            ],
            puzzle_ids: []
          ),
          library: Room.new(
            id: :library,
            name: "Library",
            objects: [
              { id: 'bookshelf', name: 'Tall Bookshelf', inspectable: true, clue_id: 'clue_06' },
              { id: 'desk', name: 'Writing Desk', inspectable: true, clue_id: 'clue_07' },
              { id: 'globe', name: 'Antique Globe', inspectable: true, clue_id: 'clue_08' }
            ],
            exits: [
              { direction: :south, target_room_id: :corridor, locked_by_puzzle_id: nil }
            ],
            puzzle_ids: [:combo_lock]
          ),
          vault: Room.new(
            id: :vault,
            name: "Vault Chamber",
            objects: [
              { id: 'safe', name: 'Wall Safe', inspectable: true, clue_id: 'clue_09' },
              { id: 'vault_door', name: 'Vault Door', inspectable: true, clue_id: nil }
            ],
            exits: [
              { direction: :east, target_room_id: :corridor, locked_by_puzzle_id: nil }
            ],
            puzzle_ids: []
          )
        }

        puzzles = {
          side_door_lock: Puzzle.new(
            id: :side_door_lock,
            room_id: :entrance,
            description: "A keypad lock on the storage room door. Four digits needed.",
            required_items: [],
            required_clues: ['clue_01'],
            solution: "4271",
            hint_tiers: [
              "The welcome sign mentions a year.",
              "It's the year the building was constructed.",
              "The sign says 'Established 4271'."
            ]
          ),
          combo_lock: Puzzle.new(
            id: :combo_lock,
            room_id: :library,
            description: "A combination lock on a desk drawer. Needs a word.",
            required_items: ['wire', 'battery'],
            required_clues: ['clue_06', 'clue_07'],
            solution: "shadow",
            hint_tiers: [
              "The bookshelf has books arranged by first letter.",
              "The desk has a note referencing 'what follows light'.",
              "The first letters spell S-H-A-D-O-W, and the note confirms it."
            ]
          ),
          final_vault_door: Puzzle.new(
            id: :final_vault_door,
            room_id: :corridor,
            description: "The final vault door. Requires a key and a code.",
            required_items: ['makeshift_key'],
            required_clues: ['clue_03', 'clue_08', 'clue_09'],
            solution: "shadow4271",
            hint_tiers: [
              "You need a key and a code. The code combines previous answers.",
              "The key is made from items found in storage. The code is two words joined.",
              "Combine the combo_lock answer with the side_door_lock answer."
            ]
          )
        }

        clues = {
          'clue_01' => Clue.new(id: 'clue_01', text: "The welcome sign reads: 'Established 4271 - Welcome to the Vault'", source_object_id: 'welcome_sign', room_id: :entrance),
          'clue_02' => Clue.new(id: 'clue_02', text: "Behind the loose bricks you find a wire.", source_object_id: 'loose_bricks', room_id: :entrance),
          'clue_03' => Clue.new(id: 'clue_03', text: "The painting depicts a shadow falling across a door.", source_object_id: 'painting', room_id: :corridor),
          'clue_04' => Clue.new(id: 'clue_04', text: "On the shelf you find a battery.", source_object_id: 'shelf', room_id: :storage),
          'clue_05' => Clue.new(id: 'clue_05', text: "Inside the crate you find a cloth.", source_object_id: 'crate', room_id: :storage),
          'clue_06' => Clue.new(id: 'clue_06', text: "Books on the shelf are arranged with first letters: S, H, A, D, O, W.", source_object_id: 'bookshelf', room_id: :library),
          'clue_07' => Clue.new(id: 'clue_07', text: "A note on the desk reads: 'What follows light? Speak the word.'", source_object_id: 'desk', room_id: :library),
          'clue_08' => Clue.new(id: 'clue_08', text: "The globe has '4271' scratched into its base.", source_object_id: 'globe', room_id: :library),
          'clue_09' => Clue.new(id: 'clue_09', text: "Inside the wall safe is a note: 'Combine what you know: word + number'.", source_object_id: 'safe', room_id: :vault)
        }

        items = ['wire', 'battery', 'cloth']

        FloorPlan.new(
          starting_room_id: :entrance,
          rooms: rooms,
          puzzles: puzzles,
          clues: clues,
          items: items
        )
      end
    end
  end
end
