#!/usr/bin/env ruby
# frozen_string_literal: true

# Split namespace_rewrite_output_v6.rb into individual files and overwrite sources.
# Steps:
#   1. Comment out uncommented header blocks (lines starting with ─)
#   2. Fix file paths from old root to current root
#   3. Split on header blocks and write each file to its target path
#   4. Report results

require 'fileutils'

INPUT_FILE = File.expand_path('namespace_rewrite_output_v6.rb', __dir__)
OLD_PREFIX = '/home/scott/projects/2026/PRJ/HQ/WL/feed/hopper/blkbx-wired/'
NEW_PREFIX = '/home/scott/projects/2026/PRJ/VICE/GATE/WORK/blkbx-wired/'

$errors = []
$written = 0
$skipped = 0

def write_file(path, body, old_prefix, new_prefix)
  return false if body.strip.empty?

  fixed_path = path.gsub(old_prefix, new_prefix)

  unless File.exist?(fixed_path)
    $errors << "File not found: #{fixed_path}"
    return false
  end

  body = body.gsub(/\A\n+/, '').gsub(/\n+\z/, "\n")
  File.write(fixed_path, body)
  true
end

raw = File.read(INPUT_FILE)
lines = raw.lines

# Step 1: Comment out uncommented header blocks and fix paths
in_header = false
output_lines = []

lines.each do |line|
  stripped = line.strip
  is_separator = stripped.start_with?('─')
  is_commented_sep = stripped.start_with?('# ─') || stripped.start_with?('#─')

  if is_separator && !in_header
    in_header = true
    output_lines << "# #{line.rstrip}\n"
  elsif is_separator && in_header
    output_lines << "# #{line.rstrip}\n"
    in_header = false
  elsif is_commented_sep
    output_lines << line
  elsif in_header
    output_lines << "# #{line.rstrip}\n"
  else
    fixed = line.gsub(OLD_PREFIX, NEW_PREFIX)
    output_lines << fixed
  end
end

File.write(INPUT_FILE, output_lines.join)
puts "✓ Header blocks commented and paths fixed in #{INPUT_FILE}"

# Step 2: Split the file into individual files
content = File.read(INPUT_FILE)
content_lines = content.lines

current_path = nil
current_body = []
in_file_header = false

content_lines.each do |line|
  stripped = line.strip

  # Detect commented FILE: header
  if stripped =~ /^#\s*FILE:\s*(.+)$/
    # Write out previous file if any
    if current_path
      if write_file(current_path, current_body.join, OLD_PREFIX, NEW_PREFIX)
        $written += 1
      else
        $skipped += 1
      end
    end

    current_path = $1.strip
    current_body = []
    in_file_header = true
    next
  end

  if in_file_header
    # Skip header comment lines until we hit actual code
    next if stripped =~ /^#\s*─/
    next if stripped =~ /^#\s*original_ns:/
    next if stripped =~ /^#\s*emit_path:/
    next if stripped =~ /^#\s*rewrites:/
    next if stripped =~ /^#\s{4,}\S.*→/  # rewrite detail lines
    next if stripped =~ /^#\s*$/          # blank comment lines in header

    # We've hit a non-header line — we're in the code body now
    in_file_header = false
    current_body << line
  elsif current_path
    current_body << line
  end
end

# Write the last file
if current_path
  if write_file(current_path, current_body.join, OLD_PREFIX, NEW_PREFIX)
    $written += 1
  else
    $skipped += 1
  end
end

puts ""
puts "Split results:"
puts "  Files written: #{$written}"
puts "  Files skipped: #{$skipped}"
puts ""
if $errors.any?
  puts "Errors (#{ $errors.size }):"
  $errors.first(20).each { |e| puts "  #{e}" }
  puts "  ... and #{ $errors.size - 20 } more" if $errors.size > 20
end
