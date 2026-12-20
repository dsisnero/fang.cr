require "time"
require "ecr"
require "json"
require "../src/fang"

# Crystal port of vendor/fang/example/main.go using Fang::Command syntax.
FORMAT_DESCRIPTION = <<-TEXT
  Pretty-print the output using a Crystal stdlib ECR template: --format=<value>
  'table':   Print output in table format (default)
  'json':    Print in JSON format
  'ecr':     Print output using the ECR template examples/message.ecr
  Use --format=json (or --format json). ECR templates compile at build time.
  See https://crystal-lang.org/api/ECR.html
  TEXT

ROOT_EXAMPLE = <<-EXAMPLE

  # Run it:
  example

  # Run it with some arguments:
  FOO=bar ZAZ="quoted value" example --name=Carlos -a -s Becker -a

  # Run a subcommand with an argument:
  example sub --async --foo=xyz --async arguments

  # Run with a quoted string:
  example sub "quoted string"

  # Subcommand aliases:
  example s "subcommand alias"
  example subcommand "subcommand alias"
  example s another --thing

  # Mix and match:
  example sub "multi-word quoted string" --name "another quoted string" -a

  # Multi-line:
  ENV_A=0 ENV_B=0 ENV_C=0 \\
    CERT_FILE=/path/to/chain.pem KEY_FILE=/path/to/key.pem \\
    example sub "quoted argument"

  # Run a subcommand's subcommand with an argument:
  example sub another args --flag

  # Pipe example:
  echo "foo" | example > bar.txt

  # Redirects:
  example < in.txt > out.txt
  example 2>&1 1>/dev/null
  example 1>&2 2>/dev/null

  # And / Or:
  foo || example
  example && foo

  # Another pipe example:
  echo 'foo' |
    example sub |
    cat -
  EXAMPLE

ANOTHER_EXAMPLE = <<-EXAMPLE

  example sub another --foo=bar
  example subcommand "subcommand alias"
  example s another --thing

  EXAMPLE

LONG_ERROR = "a super long error string that is meant to test the error handling in fang. " \
             "It should be long enough to wrap around and test the error styling and formatting " \
             "capabilities of fang. This is a test to see how well fang handles long error " \
             "messages and whether it can display them properly without breaking the layout or " \
             "causing any issues"

module ExampleFormat
  def self.render(format : String, message : String) : String
    case format
    when "", "table"
      message
    when "json"
      {"message" => message}.to_json
    when "ecr"
      ECR.render("#{__DIR__}/message.ecr").chomp
    else
      raise ArgumentError.new("unsupported format #{format.inspect}; expected table, json, or ecr")
    end
  end
end

root = Fang::Command.create(
  "example",
  use: "example [args]",
  short: "An example program!",
  long: "A little example program!\n\nIt doesn’t really do anything, but that’s the point.™",
  example: ROOT_EXAMPLE
) do |cmd, _args, options|
  if options.get?("error").try(&.to_bool?) == true
    raise "we have an error"
  end
  format = options.get?("format").try(&.as_s?) || "table"
  message = "You ran the root command. Now try --help."
  cmd.fang_stdout.puts ExampleFormat.render(format, message)
end

root.fang_persistent_flag(
  "surname", 's',
  description: "Your surname",
  type: :single,
  default: "doe"
)
root.add_flag("name", description: "Your name", type: :single, default: "jane")
root.add_flag("duration", description: "Time since your last commit", type: :single, default: "0s", hidden: true)
root.add_flag("age", description: "Your age", type: :single, default: 0, hidden: true)
root.add_flag("idk", description: "I don't know", type: :single, default: 0.0, hidden: true)
root.add_flag("async", 'a', "Run async")
root.add_flag("error", 'e', "Makes the program exit with error", hidden: true)
root.add_flag("format", description: FORMAT_DESCRIPTION, type: :single, default: "table")

root.fang_add_group("group1", "My Group")

sub = Fang::Command.create(
  "sub",
  use: "sub [command] [flags] [args]",
  short: "An example subcommand",
  group_id: "group1",
  aliases: ["subcommand", "s"],
  example: "example sub some arguments --and-flags\nexample sub another --thing"
) do |cmd, _args, _options|
  cmd.fang_stdout.puts "Ran the sub command!"
end

another = Fang::Command.create(
  "another",
  use: "another",
  short: "another sub command",
  example: ANOTHER_EXAMPLE
) do |cmd, _args, _options|
  cmd.fang_stdout.puts "Working..."
  sleep 5.seconds
  cmd.fang_stdout.puts "Done!"
end

sub.add_argument "args", description: "arguments", multiple: true, hidden: true
another.add_argument "args", description: "arguments", multiple: true, hidden: true

sub.add_command(another)
root.add_command(sub)

root.add_command(
  Fang::Command.create(
    "throw",
    use: "throw",
    short: "Throws an error",
    group_id: "group1"
  ) do |_cmd, _args, _options|
    raise LONG_ERROR
  end
)

if error = Fang.execute(root)
  exit 1
end
