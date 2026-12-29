# Loads the poker plugin's app classes for the standalone spec suite —
# under Rails they are autoloaded via the plugin's engine paths.
root = File.expand_path('../../plugins/poker/app', __dir__)
Dir.glob(File.join(root, '**/*.rb')).sort.each do |f|
  begin
    require f
  rescue LoadError, NameError
    # e.g. poker_dopler_engine.rb depends on files not shipped in this copy
  end
end
