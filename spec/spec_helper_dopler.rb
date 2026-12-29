# Spec helper for Wired-integrated tests
# Ensures Wired is activated and database is set up before running tests

require_relative 'spec_helper'
require 'tmpdir'

# Activate Wired for the test suite
Blackbox::Wired.activate!(boot: true)

# Use a temp database for tests
Blackbox::Wired.db_path = File.join(Dir.mktmpdir, 'wired_test.sqlite3')
