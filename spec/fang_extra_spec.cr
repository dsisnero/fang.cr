require "./spec_helper"

private class PlainFangCommand < Cling::Command
  getter events : Array(String) = [] of String

  def setup : Nil
    @name = "plain"
    @summary = "Plain command"
    add_argument "file", required: true
    add_option 'n', "name", description: "Name", type: :single, default: "default"
  end

  def pre_run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    @events << "pre"
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    name = options.get?("name").try(&.as_s?)
    @events << "run:#{arguments.get("file").as_s}:#{name}"
    stdout.puts "ok"
  end

  def post_run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    @events << "post"
  end
end

private def run_fang(root : Cling::Command, args : Array(String), options = [] of Fang::Option)
  ENV["__FANG_TEST_WIDTH"] = "45"
  out_io = IO::Memory.new
  err_io = IO::Memory.new
  root.stdout = out_io
  root.stderr = err_io
  root.args = args
  result = Fang.execute(root, options)
  {result, out_io.to_s, err_io.to_s}
end

describe Fang do
  it "reads VERSION from shard.yml" do
    shard_yml = File.read(File.join(__DIR__, "..", "shard.yml"))
    version_line = shard_yml.split('\n').find(&.starts_with?("version:")).not_nil!
    version_line.split(':').last.strip.should eq(Fang::VERSION)
  end

  it "uses Fang::VERSION as the default version" do
    root = Fang::Command.new("app", short: "An app")
    err, out, _err = run_fang(root, ["--version"])
    err.should be_nil
    out.should eq("app version #{Fang::VERSION}\n")
  end

  describe "execution" do
    it "parses flags and arguments for a runnable command" do
      root = Fang::Command.create("app", short: "An app", use: "app [args]") do |cmd, args, opts|
        tags = opts.get?("tags").try(&.as_a)
        cmd.fang_stdout.puts "file=#{args.get("file").as_s} name=#{opts.get?("name").try(&.raw)} " \
                             "surname=#{opts.get?("surname").try(&.raw)} async=#{opts.has?("async")} tags=#{tags.inspect}"
      end
      root.add_argument "file", required: true
      root.add_flag "name", description: "the name", type: :single, default: "default"
      root.add_flag "surname", 's', "the surname", type: :single, default: ""
      root.add_flag "async", 'a', "async?", type: :none, default: false
      root.add_flag "tags", 't', "tags", type: :multiple, default: [] of String

      err, out, _err = run_fang(root, ["--name=Carlos", "-a", "-t", "a,b", "-t", "c", "file.txt"])
      err.should be_nil
      out.should eq("file=file.txt name=Carlos surname= async=true tags=[\"a\", \"b\", \"c\"]\n")

      err, out, _err = run_fang(root, ["-sBecker", "second.txt"])
      err.should be_nil
      out.should eq("file=second.txt name=default surname=Becker async=false tags=[]\n")
    end

    it "works with plain Cling commands and their lifecycle hooks" do
      command = PlainFangCommand.new
      err, out, _err = run_fang(command, ["data.txt", "-n", "Bob"])
      err.should be_nil
      out.should eq("ok\n")
      command.events.should eq(["pre", "run:data.txt:Bob", "post"])
    end

    it "handles run errors" do
      root = Fang::Command.create("app", short: "An app") do |_cmd, _args, _opts|
        raise "we have an error"
      end
      err, _out, err_out = run_fang(root, [] of String)
      err.should_not be_nil
      err_out.should contain("ERROR")
      err_out.should contain("We have an error.")
    end

    it "reports unknown shorthand flags as usage errors" do
      root = Fang::Command.create("app", short: "An app") { |_cmd, _args, _opts| nil }
      err, _out, err_out = run_fang(root, ["-z"])
      err.should_not be_nil
      err.should be_a(Fang::CommandError)
      err_out.should contain("Unknown shorthand flag: 'z' in -z.")
      err_out.should contain("Try --help for usage.")
    end

    it "reports missing flag arguments" do
      root = Fang::Command.create("app", short: "An app") { |_cmd, _args, _opts| nil }
      root.add_flag "name", description: "the name", type: :single, default: "default"
      err, _out, err_out = run_fang(root, ["--name"])
      err.should_not be_nil
      err_out.should contain("Flag needs an argument: --name.")
    end

    it "validates positional arguments" do
      root = Fang::Command.create("app", short: "An app") { |_cmd, _args, _opts| nil }
      root.fang_args_validator = ->(c : Cling::Command, a : Array(String)) { Fang.no_args(c, a) }
      err, _out, err_out = run_fang(root, ["extra"])
      err.should_not be_nil
      err_out.should contain("Unknown command \"extra\" for \"app\".")
    end

    it "reports missing required Cling arguments" do
      command = PlainFangCommand.new
      err, _out, err_out = run_fang(command, [] of String)
      err.should_not be_nil
      err_out.should contain("Missing required argument: file.")
    end

    it "respects Cling exit_program codes" do
      root = Fang::Command.create("app", short: "An app") do |_cmd, _args, _opts|
        raise Cling::ExitProgram.new(0)
      end
      err, _out, _err = run_fang(root, [] of String)
      err.should be_nil

      root2 = Fang::Command.create("app", short: "An app") do |_cmd, _args, _opts|
        raise Cling::ExitProgram.new(2)
      end
      err2, _out, err_out2 = run_fang(root2, [] of String)
      err2.should be_a(Fang::ExitError)
      err2.as(Fang::ExitError).code.should eq(2)
      err_out2.should eq("")
    end

    it "appends the abbreviated commit to versions" do
      root = Fang::Command.new("app", short: "An app")
      err, out, _err = run_fang(
        root,
        ["--version"],
        [Fang.with_version("v1.2.3"), Fang.with_commit("abcdefg1234")]
      )
      err.should be_nil
      out.should eq("app version v1.2.3 (abcdefg)\n")
    end
  end

  describe "completions" do
    it "generates scripts for every shell" do
      expected = {
        "bash"       => ["demo", "__complete"],
        "zsh"        => ["demo", "__complete"],
        "fish"       => ["demo", "__complete"],
        "powershell" => ["demo", "__complete"],
      }
      expected.each do |shell, needles|
        root = Fang::Command.new("demo", short: "Demo")
        err, out, _err = run_fang(root, ["completion", shell])
        err.should be_nil
        needles.each { |needle| out.should contain(needle) }
      end
    end

    it "switches nushell to the no-description completion command" do
      root = Fang::Command.new("demo", short: "Demo")
      err, out, _err = run_fang(root, ["completion", "nushell", "--no-descriptions"])
      err.should be_nil
      out.should contain("__completeNoDesc")
    end
  end

  describe "man pages" do
    it "renders a roff man page" do
      root = Fang::Command.new("demo", short: "A demo", long: "A longer description")
      root.add_flag "verbose", 'v', "be verbose", type: :none, default: false
      page, err = Fang.manpage_for_cobra(1_u32, root)
      err.should be_nil
      page.should start_with(".TH DEMO 1 \"")
      page.should contain(".SH NAME\ndemo - A demo")
      page.should contain(".SH SYNOPSIS")
      page.should contain(".SH DESCRIPTION\nA longer description")
      page.should contain(".SH OPTIONS")
      page.should contain("\\fB-v, --verbose\\fP")
    end

    it "escapes roff text" do
      doc = Fang::RoffDocument.new
      doc.text("a.b\\c")
      doc.string.should eq("a\\&.b\\ec")
    end
  end

  describe "color schemes" do
    it "provides the default light and dark schemes" do
      light = Fang.default_color_scheme(Lipgloss.light_dark(false))
      light.base.should eq(Lipgloss::Color.from_hex("#3A3943"))
      light.flag.should eq(Lipgloss::Color.from_hex("#0CB37F"))
      light.error_header.should eq({Lipgloss::Color.from_hex("#FFFAF1"), Lipgloss::Color.from_hex("#FF388B")})

      dark = Fang.default_color_scheme(Lipgloss.light_dark(true))
      dark.base.should eq(Lipgloss::Color.from_hex("#ECEBF0"))
      dark.flag.should eq(Lipgloss::Color.from_hex("#12C78F"))
      dark.codeblock.should eq(Lipgloss::Color.from_hex("#2F2E36"))

      deprecated = Fang.default_theme(false)
      deprecated.base.should eq(light.base)
    end

    it "provides the ANSI color scheme" do
      scheme = Fang.ansi_color_scheme(Lipgloss.light_dark(false))
      scheme.base.should eq(Lipgloss::Color::BLACK)
      scheme.title.should eq(Lipgloss::Color::BLUE)
      scheme.flag.should eq(Lipgloss::Color::MAGENTA)
      scheme.error_header.should eq({Lipgloss::Color::BLACK, Lipgloss::Color::RED})
    end

    it "builds styles without raising for the ANSI scheme" do
      styles = Fang.make_styles(Fang.ansi_color_scheme(Lipgloss.light_dark(false)))
      styles.title.render("usage").should contain("USAGE")
    end
  end
end
