require "./spec_helper"

module FangSpecHelpers
  TESTDATA = File.join(__DIR__, "testdata")

  def self.golden(name : String) : String
    File.read(File.join(TESTDATA, name))
  end

  def self.exercise_once(
    mkroot : Proc(Fang::Command),
    args : Array(String),
    golden_name : String,
    expect_error : Bool,
    options : Array(Fang::Option) = [] of Fang::Option,
  ) : Nil
    ENV["__FANG_TEST_WIDTH"] = "45"
    root = mkroot.call
    stdout = IO::Memory.new
    stderr = IO::Memory.new
    root.stdout = stdout
    root.stderr = stderr
    root.args = args
    err = Fang.execute(root, options)
    if expect_error
      err.should_not be_nil
      stderr.to_s.should eq(golden(golden_name))
    else
      err.should be_nil
      expected = golden(golden_name).gsub("unknown (built from source)", Fang::VERSION)
      stdout.to_s.should eq(expected)
    end
  end

  def self.exercise(base : String, mkroot : Proc(Fang::Command), options : Array(Fang::Option) = [] of Fang::Option) : Nil
    exercise_once(mkroot, ["--nope-nope-nope"], "#{base}/error.golden", true, options)
    exercise_once(mkroot, ["--version"], "#{base}/version.golden", false, options)
    exercise_once(mkroot, ["--help"], "#{base}/help.golden", false, options)
  end
end

describe Fang do
  describe "Setup" do
    it "simple" do
      mkroot = -> { Fang::Command.new("simple") }
      FangSpecHelpers.exercise("TestSetup/simple", mkroot)
    end

    it "custom error handler" do
      mkroot = -> { Fang::Command.new("simple") }
      handler = ->(w : IO, styles : Fang::Styles, err : Exception) do
        w << "Custom error handler: #{err.message}\n"
        nil
      end
      FangSpecHelpers.exercise_once(
        mkroot,
        ["nope"],
        "TestSetup/custom_error_handler.golden",
        true,
        [Fang.with_error_handler(handler)]
      )
    end

    it "complete" do
      mkroot = -> { Fang::Command.new("simple", short: "Short help", long: "Long help") }
      FangSpecHelpers.exercise("TestSetup/complete", mkroot)
      FangSpecHelpers.exercise_once(mkroot, ["man", "-h"], "TestSetup/complete/man.golden", false)
      FangSpecHelpers.exercise_once(mkroot, ["completion", "nushell"], "TestSetup/complete/nushell.golden", false)
    end

    it "use with args" do
      mkroot = -> { Fang::Command.new("simple", use: "simple [args] [something-else]", short: "Short help", long: "Long help") }
      FangSpecHelpers.exercise("TestSetup/use_with_args", mkroot)
    end

    it "use with optional arg before required" do
      mkroot = -> do
        root = Fang::Command.new("simple", short: "Short help")
        update = Fang::Command.create(
          "update",
          use: "update [<id> | <branch>] <note-id>",
          short: "a sub command"
        ) { |_cmd, _args, _opts| nil }
        root.add_command(update)
        root
      end
      FangSpecHelpers.exercise("TestSetup/use_with_optional_arg_before_required", mkroot)
      FangSpecHelpers.exercise_once(
        mkroot,
        ["update", "--help"],
        "TestSetup/use_with_optional_arg_before_required/help-sub.golden",
        false
      )
    end

    it "without completions" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "no completions")
        cmd.fang_args_validator = ->(c : Cling::Command, a : Array(String)) { Fang.no_args(c, a) }
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/without_completions", mkroot, [Fang.without_completions])
    end

    it "without manpage" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "no manpages")
        cmd.fang_args_validator = ->(c : Cling::Command, a : Array(String)) { Fang.no_args(c, a) }
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/without_manpage", mkroot, [Fang.without_manpage])
    end

    it "without version" do
      mkroot = -> { Fang::Command.new("simple") }
      FangSpecHelpers.exercise_once(
        mkroot,
        ["--version"],
        "TestSetup/without_version.golden",
        true,
        [Fang.without_version]
      )
    end

    it "with version and hash" do
      mkroot = -> { Fang::Command.new("simple") }
      FangSpecHelpers.exercise(
        "TestSetup/with_version_and_hash",
        mkroot,
        [Fang.with_version("v1.2.3"), Fang.with_commit("aaabbb")]
      )
    end

    it "with flags" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "Short help", long: "Long help")
        cmd.add_flag("string1", description: "a string flag", type: :single, default: "default-value")
        cmd.add_flag("string2", description: "a string flag", type: :single, default: "")
        cmd.add_flag("string3", 's', "a string flag", type: :single, default: "")
        cmd.add_flag("int1", description: "an int flag", type: :single, default: 0)
        cmd.add_flag("int2", description: "an int flag", type: :single, default: 10)
        cmd.add_flag("int3", 'i', "an int flag", type: :single, default: 10)
        cmd.add_flag("float1", description: "a float flag", type: :single, default: 0.0)
        cmd.add_flag("float2", description: "a float flag", type: :single, default: 10.0)
        cmd.add_flag("float3", 'f', "a float flag", type: :single, default: 10.0)
        cmd.add_flag("bool1", description: "a bool flag", type: :none, default: false)
        cmd.add_flag("bool2", description: "a bool flag", type: :none, default: true)
        cmd.add_flag("bool3", 'b', "a bool flag", type: :none, default: true)
        cmd.add_flag("hidden", 'z', "a bool flag", type: :none, default: true, hidden: true)
        cmd.add_flag("no-help", description: "")
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/with_flags", mkroot)
    end

    it "with subcommands" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "Short help")
        sub = Fang::Command.new(
          "sub1",
          use: "sub1",
          short: "a sub command",
          example: "simple sub1 some args"
        )
        sub2 = Fang::Command.new(
          "sub2",
          use: "sub2 [args]",
          short: "yet another sub command",
          example: "simple sub1 sub2 args --help"
        )
        sub.add_command(sub2)
        cmd.add_command(sub)
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/with_subcommands", mkroot)
      FangSpecHelpers.exercise_once(mkroot, ["sub1", "--help"], "TestSetup/with_subcommands/help-sub.golden", false)
      FangSpecHelpers.exercise_once(mkroot, ["sub1", "sub2", "--help"], "TestSetup/with_subcommands/help-sub-sub.golden", false)
    end

    it "with command groups" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "Short help")
        cmd.fang_add_group("1", "First group")
        cmd.fang_add_group("2", "Second group")
        cmd.add_command(Fang::Command.new("sub-cmd", short: "a sub command"))
        cmd.add_command(Fang::Command.new("sub-cmd-2", short: "a sub command", group_id: "1"))
        cmd.add_command(Fang::Command.new("sub-cmd-3", short: "a sub command", group_id: "2"))
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/with_command_groups", mkroot)
    end

    it "with help sections" do
      mkroot = -> do
        cmd = Fang::Command.new("simple", short: "Short help")
        cmd.add_flag("verbose-output", description: "Print more output", type: :none, default: false)
        cmd
      end
      sections = ->(c : Cling::Command) do
        [
          Fang::HelpSection.new(
            title: "environment",
            items: [
              Fang::HelpItem.new("APP_DEBUG", "Enable debug mode"),
              Fang::HelpItem.new("APP_LOG_LEVEL", "Set the log level"),
            ],
            text: "Variables override flags."
          ),
        ]
      end
      FangSpecHelpers.exercise_once(
        mkroot,
        ["--help"],
        "TestSetup/with_help_sections.golden",
        false,
        [Fang.with_help_sections(sections)]
      )
    end

    it "with examples" do
      example = <<-EXAMPLE

        # Run it:
        example

        # Run it with some arguments:
        FOO=bar ZAZ="quoted value" example --name=Carlos -a -s Becker -a

        # Run a subcommand with an argument:
        example sub --async --name=xyz --async arguments

        # Run with a quoted string:
        example sub "quoted string"

        # Mix and match:
        example sub "multi-word quoted string" --name "another quoted string" -a

        # Multi-line:
        ENV_A=0 ENV_B=0 ENV_C=0 \\
          CERT_FILE=/path/to/chain.pem KEY_FILE=/path/to/key.pem \\
          example sub "quoted argument"

        # Run a subcommand's subcommand with an argument:
        example sub another args --async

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
      mkroot = -> do
        cmd = Fang::Command.new("example", short: "Short help", example: example)
        sub = Fang::Command.new("sub", use: "sub", short: "a sub command")
        cmd.add_command(sub)
        sub.add_command(Fang::Command.new("another", use: "another", short: "Another sub command"))
        cmd.add_flag("name", description: "the name", type: :single, default: "")
        cmd.add_flag("surname", 's', "the surname", type: :single, default: "")
        cmd.add_flag("async", 'a', "async?", type: :none, default: false)
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/with_examples", mkroot)
    end

    it "with multiline flag descriptions" do
      description = [
        "Pretty-print the output using a Go template or one of the following special values",
        "'table':            Print output in table format with column headers (default)",
        "'table TEMPLATE':   Print output in table format using the given Go template",
        "'json':             Print in JSON format",
        "'TEMPLATE':         Print output using the given Go template.",
        "Refer to https://docs.docker.com/go/formatting/ for more information about formatting output with templates",
      ].join("\n")
      mkroot = -> do
        cmd = Fang::Command.new("multiline", short: "Test multiline flag descriptions")
        cmd.add_flag("format", description: description, type: :single, default: "table")
        cmd.add_flag("simple", description: "A simple single-line flag", type: :single, default: "")
        cmd
      end
      FangSpecHelpers.exercise("TestSetup/with_multiline_flag_descriptions", mkroot)
    end
  end

  it "distinguishes additional help topics" do
    root = Fang::Command.new("topics", short: "Commands and reference documentation")
    root.fang_add_group("work", "Work commands")
    root.add_command(Fang::Command.new("guide", short: "Read the guide"))
    root.add_command(Fang::Command.new("formats", short: "Supported formats", group_id: "work"))
    root.add_command(Fang::Command.new("hidden-topic", hidden: true))
    root.add_command(Fang::Command.create("run", short: "Run the application") { |_c, _a, _o| nil })
    root.add_command(Fang::Command.create("work", short: "Run a task", group_id: "work") { |_c, _a, _o| nil })
    reference = Fang::Command.new("reference", short: "Reference topics")
    reference.add_command(Fang::Command.new("details", short: "More details"))
    root.add_command(reference)
    remote = Fang::Command.new("remote", short: "Manage remotes")
    remote.add_command(Fang::Command.create("list") { |_c, _a, _o| nil })
    root.add_command(remote)

    ENV["__FANG_TEST_WIDTH"] = "45"
    stdout = IO::Memory.new
    stderr = IO::Memory.new
    root.stdout = stdout
    root.stderr = stderr
    root.args = ["--help"]
    err = Fang.execute(root)
    err.should be_nil
    output = stdout.to_s
    commands, topics = output.split("ADDITIONAL HELP TOPICS", 2)
    topics.should_not be_nil
    ["guide", "formats", "reference"].each do |topic|
      commands.should_not contain("    #{topic}")
      topics.not_nil!.should contain("    #{topic}")
    end
    ["run", "work", "remote [command]", "help [command]"].each do |command|
      commands.should contain("    #{command}")
      topics.not_nil!.should_not contain("    #{command}")
    end
    commands.should contain("WORK COMMANDS")
    output.should_not contain("hidden-topic")
    output.should eq(FangSpecHelpers.golden("TestAdditionalHelpTopics.golden"))
  end

  describe "title_first_word" do
    cases = [
      {"simple string", "hello world", "Hello world"},
      {"leading whitespace preserved", "  hello world", "  Hello world"},
      {"newline preserved", "hello\nworld", "Hello\nworld"},
      {"tab preserved", "hello\tworld", "Hello\tworld"},
      {"empty string", "", ""},
      {"only whitespace", "   ", "   "},
      {"single word", "hello", "Hello"},
      {"already capitalized", "Hello world", "Hello world"},
      {"error prefix gets capitalized", "error: something happened", "Error: something happened"},
      {"Error prefix preserved", "Error: something happened", "Error: something happened"},
      {"multiline error message with error prefix", "error:\ndetails here\nmore info", "Error:\ndetails here\nmore info"},
      {"multiline error message with Error prefix", "Error:\ndetails here\nmore info", "Error:\ndetails here\nmore info"},
      {"mixed whitespace", "\t\n  hello\tworld", "\t\n  Hello\tworld"},
      {"number first word", "1234 world", "1234 world"},
      {"single letter", "a cat", "A cat"},
      {"accented character", "été chaud", "Été chaud"},
      {"punctuation first word", "- item", "- item"},
      {"all caps", "ABC", "Abc"},
      {"all caps with second word", "ABC def", "Abc def"},
      {"CJK characters", "你好 世界", "你好 世界"},
      {"CJK characters with newline", "你好\n世界", "你好\n世界"},
    ]

    cases.each do |name, input, expected|
      it name do
        Fang.title_first_word(input).should eq(expected)
      end
    end
  end

  describe "is_usage_error" do
    ["flag needs an argument: 'foo'", "unknown flag: 'bar'", "unknown shorthand flag: 'b'",
     "unknown command 'baz'", "invalid argument 'qux'"].each do |message|
      it "recognizes #{message}" do
        Fang.is_usage_error(Exception.new(message)).should be_true
      end
    end

    it "rejects other errors" do
      Fang.is_usage_error(Exception.new("this is not a usage error")).should be_false
    end
  end
end
