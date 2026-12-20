module Fang
  {% begin %}
    {% version_line = read_file("#{__DIR__}/../shard.yml").lines.select(&.starts_with?("version:")).first %}
    VERSION = {{ version_line.split(":").last.strip }}
  {% end %}
end

require "cling"
require "lipgloss"
require "colorprofile"
require "ansi"

require "./fang/writer"
require "./fang/options"
require "./fang/theme"
require "./fang/command"
require "./fang/errors"
require "./fang/error"
require "./fang/validators"
require "./fang/help"
require "./fang/completion"
require "./fang/manpage"
require "./fang/runner"
