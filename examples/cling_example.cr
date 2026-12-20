require "time"
require "ecr"
require "json"
require "../src/fang"

# Crystal port of vendor/fang/example/main.go using Cling::Command syntax.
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

class AnotherCommand < Cling::Command
  def setup : Nil
    @name = "another"
    self.use = "another"
    @summary = "another sub command"
    self.example = ANOTHER_EXAMPLE
    add_argument "args", description: "arguments", multiple: true, hidden: true
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    stdout.puts "Working..."
    sleep 5.seconds
    stdout.puts "Done!"
  end
end

class SubCommand < Cling::Command
  def setup : Nil
    @name = "sub"
    self.use = "sub [command] [flags] [args]"
    @summary = "An example subcommand"
    @group_id = "group1"
    add_aliases "subcommand", "s"
    self.example = "example sub some arguments --and-flags\nexample sub another --thing"
    add_argument "args", description: "arguments", multiple: true, hidden: true
    add_command AnotherCommand.new
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    stdout.puts "Ran the sub command!"
  end
end

class ThrowCommand < Cling::Command
  def setup : Nil
    @name = "throw"
    self.use = "throw"
    @summary = "Throws an error"
    @group_id = "group1"
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    raise LONG_ERROR
  end
end

class ExampleCommand < Cling::Command
  def setup : Nil
    @name = "example"
    self.use = "example [args]"
    @summary = "An example program!"
    @description = "A little example program!\n\nIt doesn’t really do anything, but that’s the point.™"
    self.example = ROOT_EXAMPLE

    fang_persistent_flag(
      "surname", 's',
      description: "Your surname",
      type: :single,
      default: "doe"
    )
    add_option "name", description: "Your name", type: :single, default: "jane"
    add_option "duration", description: "Time since your last commit",
      type: :single, default: "0s", hidden: true
    add_option "age", description: "Your age", type: :single, default: 0, hidden: true
    add_option "idk", description: "I don't know", type: :single, default: 0.0, hidden: true
    add_option 'a', "async", description: "Run async"
    add_option 'e', "error", description: "Makes the program exit with error", hidden: true
    add_option "format", description: FORMAT_DESCRIPTION, type: :single, default: "table"

    fang_add_group "group1", "My Group"
    add_command SubCommand.new
    add_command ThrowCommand.new
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    if options.get?("error").try(&.to_bool?) == true
      raise "we have an error"
    end
    format = options.get?("format").try(&.as_s?) || "table"
    message = "You ran the root command. Now try --help."
    stdout.puts ExampleFormat.render(format, message)
  end
end

root = ExampleCommand.new
if error = Fang.execute(root)
  exit 1
end
