require "tmpdir"
module Blackbox
  module Wired
    # Files explicitly required by lib/blackbox.rb in its own ordering — they
    # may depend on constants loaded later in that file, so the subtree glob
    # below must not load them early.
    INTEGRATION_FILES = %w[
      events/wired_event events/event_store event_bridge work_bridge
      workspace_integration profile_integration interaction_integration
      behavior_stack_integration clock_integration representation_integration
    ].freeze

    # Load the subtree, retrying files that fail on unresolved constants until
    # a fixpoint — the files carry no explicit require_relative for their
    # superclass/mixin dependencies, so load order must be discovered.
    excluded = INTEGRATION_FILES.map { |f| File.join(__dir__, 'wired', "#{f}.rb") }
    pending = Dir.glob(File.join(__dir__, 'wired/**/*.rb')).sort - excluded
    loop do
      still_pending = pending.reject do |f|
        begin
          require f
          true
        rescue NameError, LoadError
          false
        end
      end
      break if still_pending.empty? || still_pending.size == pending.size
      pending = still_pending
    end
    pending.each { |f| require f } # re-raise the first real failure

    class << self
      attr_reader :loaded

      def active?
        !!@loaded
      end

      def activate!(boot: true)
        return true if @loaded

        ensure_wired_tables!
        boot_wired! if boot
        install_event_bridge!

        @loaded = true
        true
      end

      def deactivate!
        @loaded = false
      end

      def install_event_bridge!
        return unless defined?(Blackbox::Wired::EventBridge)

        Blackbox::Wired::EventBridge.install!
      end

      # Legacy standalone-store path — kept for API compat with the vendored
      # Wired era. Event persistence now goes through AR `wired_events`.
      def db_path
        @db_path ||= File.join(Dir.tmpdir, "blackbox_#{Blackbox::VERSION}_wired.sqlite3")
      end

      attr_writer :db_path

      private

      def ensure_wired_tables!
        return if ActiveRecord::Base.connection.table_exists?("wired_events")

        ActiveRecord::Schema.define do
          create_table "wired_events" do |t|
            t.string  :aggregate_type, null: false
            t.string  :aggregate_id,   null: false
            t.string  :event_type,     null: false
            t.text    :payload,        null: false
            t.string  :clock_source
            t.integer :sequence,       null: false, default: 1
            t.timestamps
          end
          add_index "wired_events", [:aggregate_id, :sequence], unique: true
          add_index "wired_events", :event_type
          add_index "wired_events", :clock_source
        end
      end

      def boot_wired!
        Rez.register_handler("wired", Wired::Routing::LocationHandler) if defined?(Rez)
        Wired::Clocks::ClockRegistry.ensure_defaults! if defined?(Wired::Clocks::ClockRegistry)
        Wired::Engines::TickHandler.subscribe! if defined?(Wired::Engines::TickHandler)
        Wired::Adapters::GuiseVentAdapter.install! if defined?(Wired::Adapters::GuiseVentAdapter)
        Wired::I18n::LocationLoader.load!(reload: true, strict: false) if defined?(Wired::I18n::LocationLoader)
      rescue => e
        logger = defined?(Rails) ? Rails.logger : nil
        logger&.warn("[Blackbox::Wired] Boot failed: #{e.message}")
      end

    end
  end
end

# Location of the wired subtree — retained for the vendored-era VENDOR_PATH API.
Blackbox::Wired.const_set(:VENDOR_PATH, __dir__) unless Blackbox::Wired.const_defined?(:VENDOR_PATH)

# Top-level namespace alias — activate! promises `Wired::` availability.
::Wired = Blackbox::Wired unless defined?(::Wired)
