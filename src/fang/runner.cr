require "cling"
require "set"
require "./command"
require "./errors"
require "./theme"
require "./help"
require "./error"
require "./completion"
require "./validators"
require "./manpage"

module Fang
  # Cobra-compatible command resolution on top of Cling's command tree.
  def self.has_no_opt_def_val?(name : String, cmd : Cling::Command) : Bool
    option = cmd.fang_find_long_option(name)
    return false unless option
    option.type.none?
  end

  def self.short_has_no_opt_def_val?(name : String, cmd : Cling::Command) : Bool
    return false if name.empty?
    option = cmd.fang_find_short_option(name[0])
    return false unless option
    option.type.none?
  end

  def self.strip_flags(args : Array(String), cmd : Cling::Command) : Array(String)
    return args if args.empty?

    commands = [] of String
    i = 0
    while i < args.size
      s = args[i]
      i += 1
      if s == "--"
        break
      elsif s.starts_with?("--") && !s.includes?("=") && !has_no_opt_def_val?(s[2..], cmd)
        remaining = args.size - i
        if remaining <= 1
          break
        else
          i += 1
        end
      elsif s.starts_with?("-") && !s.includes?("=") && s.size == 2 &&
            !short_has_no_opt_def_val?(s[1, 1], cmd)
        remaining = args.size - i
        if remaining <= 1
          break
        else
          i += 1
        end
      elsif !s.empty? && !s.starts_with?("-")
        commands << s
      end
    end
    commands
  end

  def self.args_minus_first_x(args : Array(String), x : String, cmd : Cling::Command) : Array(String)
    return args if args.empty?

    pos = 0
    while pos < args.size
      s = args[pos]
      if s == "--"
        break
      elsif (s.starts_with?("--") && !s.includes?("=") && !has_no_opt_def_val?(s[2..], cmd)) ||
            (s.starts_with?("-") && !s.includes?("=") && s.size == 2 &&
            !short_has_no_opt_def_val?(s[1, 1], cmd))
        pos += 2
      elsif !s.starts_with?("-")
        if s == x
          return args[0...pos] + args[(pos + 1)..]
        end
        pos += 1
      else
        pos += 1
      end
    end
    args
  end

  private def self.find_inner(cmd : Cling::Command, args : Array(String)) : Tuple(Cling::Command, Array(String))
    args_wo_flags = strip_flags(args, cmd)
    return {cmd, args} if args_wo_flags.empty?

    next_sub = args_wo_flags[0]
    child = cmd.children.values.find { |c| c.fang_name == next_sub || c.aliases.includes?(next_sub) }
    if child
      find_inner(child, args_minus_first_x(args, next_sub, cmd))
    else
      {cmd, args}
    end
  end

  def self.find_command(root : Cling::Command, args : Array(String)) : Tuple(Cling::Command, Array(String), Exception?)
    cmd, remaining = find_inner(root, args)
    if cmd.fang_args_validator.nil?
      if err = legacy_args(cmd, strip_flags(remaining, cmd))
        return {cmd, remaining, err}
      end
    end
    {cmd, remaining, nil}
  end

  def self.legacy_args(cmd : Cling::Command, args : Array(String)) : Exception?
    return nil if cmd.children.empty?
    return nil unless cmd.arguments.empty?

    if cmd.parent.nil? && !args.empty?
      return CommandError.new(
        "unknown command #{go_quote(args[0])} for #{go_quote(cmd.fang_command_path)}#{find_suggestions(cmd, args[0])}"
      )
    end
    nil
  end

  def self.find_suggestions(cmd : Cling::Command, typed_name : String) : String
    return "" if cmd.fang_disable_suggestions?

    suggestions = [] of String
    cmd.fang_commands.each do |sub|
      next unless sub.fang_available_command?
      distance = levenshtein(typed_name, sub.fang_name)
      if distance <= 2 || sub.fang_name.downcase.starts_with?(typed_name.downcase)
        suggestions << sub.fang_name
      end
    end
    return "" if suggestions.empty?

    sb = String.build do |io|
      io << "\n\nDid you mean this?\n"
      suggestions.each { |s| io << "\t" << s << "\n" }
    end
    sb
  end

  def self.levenshtein(a : String, b : String) : Int32
    achars = a.chars
    bchars = b.chars
    previous = (0..bchars.size).to_a
    achars.each_with_index do |ac, i|
      current = [i + 1]
      bchars.each_with_index do |bc, j|
        cost = ac == bc ? 0 : 1
        current << [previous[j + 1] + 1, current[j] + 1, previous[j] + cost].min
      end
      previous = current
    end
    previous.last
  end

  class ParsedFlags
    getter options : Cling::Options
    getter changed : Set(String)
    getter bool_values : Hash(String, Bool)
    getter positionals : Array(String)

    def initialize(@options, @changed, @bool_values, @positionals)
    end

    def help? : Bool
      @bool_values["help"]? == true
    end

    def version? : Bool
      @bool_values["version"]? == true
    end
  end

  class Runner
    def initialize(@root : Cling::Command, @settings : Settings, @args : Array(String))
    end

    def run : Exception?
      init_default_help_cmd
      init_complete_cmd
      Fang.init_default_completion_cmd(@root, @args)
      cmd, cmd_args, err = Fang.find_command(@root, @args)
      return err if err

      execute_command(cmd, cmd_args)
    rescue ex : Exception
      ex
    end

    def render_help(cmd : Cling::Command) : Nil
      writer = ColorWriter.new(cmd.fang_stdout)
      styles = Fang.make_styles(Fang.must_colorscheme(@settings.colorscheme))
      Fang.help_fn(cmd, writer, styles, @settings.help_sections)
    end

    def init_default_help_flag(cmd : Cling::Command) : Nil
      return unless cmd.fang_find_long_option("help").nil?
      name = cmd.fang_display_name
      usage = name.empty? ? "help for this command" : "help for #{name}"
      short = cmd.fang_find_short_option('h').nil? ? 'h' : nil
      cmd.add_flag("help", short, usage, type: :none)
    end

    def init_default_version_flag(cmd : Cling::Command) : Nil
      version = cmd.fang_version
      return if version.nil? || version.empty?
      return unless cmd.fang_find_long_option("version").nil?
      name = cmd.fang_display_name
      usage = name.empty? ? "version for this command" : "version for #{name}"
      short = cmd.fang_find_short_option('v').nil? ? 'v' : nil
      cmd.add_flag("version", short, usage, type: :none)
    end

    private def init_default_help_cmd : Nil
      return if @root.children.empty?

      help_cmd = @root.fang_help_command
      if help_cmd.nil?
        display = @root.fang_display_name
        help_cmd = Fang::Command.new(
          "help",
          use: "help [command]",
          short: "Help about any command",
          long: "Help provides help for any command in the application.\n" \
                "Simply type #{display} help [path to command] for full details.",
          runnable: true
        )
        help_cmd_id = help_cmd
        help_cmd.fang_run = ->(cmd : Cling::Command, args : Array(String), _options : Cling::Options) do
          target, _remaining, e = Fang.find_command(@root, args)
          if !e.nil? || target.nil?
            cmd.fang_stdout << "Unknown help topic #{Fang.go_quote(args.join(" "))}\n"
            cmd.fang_stdout << default_usage_string(@root)
          else
            init_default_help_flag(target)
            init_default_version_flag(target)
            render_help(target)
          end
          nil
        end
        @root.fang_help_command = help_cmd
      end

      if existing = @root.fang_help_command
        @root.fang_remove_command(existing) if @root.children.values.any?(&.same?(existing))
        @root.add_command(existing)
      end
    end

    private def init_complete_cmd : Nil
      # Cobra only creates the hidden __complete command when it is being
      # invoked. Matching that lazy behavior keeps the command tree identical
      # to what cobra exposes to normal commands.
      return if @args.empty?
      first = @args[0]
      return unless first == SHELL_COMP_REQUEST_CMD || first == SHELL_COMP_NO_DESC_REQUEST_CMD

      complete = Fang::Command.new(
        SHELL_COMP_REQUEST_CMD,
        use: "#{SHELL_COMP_REQUEST_CMD} [command-line]",
        short: "Request shell completion choices for the specified command-line",
        long: "#{SHELL_COMP_REQUEST_CMD} is a special command that is used by the shell completion logic\n" \
              "to request completion choices for the specified command-line.",
        hidden: true,
        aliases: [SHELL_COMP_NO_DESC_REQUEST_CMD],
        runnable: true
      )
      complete.fang_disable_flags_in_use_line = true
      complete.fang_args_validator = Fang.minimum_n_args(1)
      complete.fang_run = ->(cmd : Cling::Command, args : Array(String), _options : Cling::Options) do
        to_complete = args.empty? ? "" : args.last
        trimmed = args.size > 1 ? args[0...-1] : [] of String
        final_cmd, _rem, _err = Fang.find_command(@root, trimmed)
        completions = completion_candidates(final_cmd, trimmed, to_complete)
        no_desc = cmd.fang_name == SHELL_COMP_NO_DESC_REQUEST_CMD
        completions.each do |comp|
          comp = comp.split('\t', 2).first if no_desc
          comp = comp.split('\n', 2).first
          cmd.fang_stdout << comp.strip << "\n"
        end
        cmd.fang_stdout << ":4\n"
        nil
      end
      @root.add_command(complete)
    end

    private def completion_candidates(cmd : Cling::Command, _args : Array(String), to_complete : String) : Array(String)
      result = [] of String
      cmd.fang_commands.each do |sub|
        next if sub.hidden?
        if sub.fang_available_command? && sub.fang_name.starts_with?(to_complete)
          result << "#{sub.fang_name}\t#{sub.summary || ""}"
        end
      end
      cmd.fang_sorted_options.each do |opt|
        next if opt.hidden?
        flag = "--#{opt.long}"
        next unless flag.starts_with?(to_complete)
        result << "#{flag}\t#{opt.description || ""}"
      end
      result
    end

    private def default_usage_string(c : Cling::Command) : String
      String.build do |io|
        io << "Usage:"
        io << "\n  " << c.fang_use_line if c.fang_runnable?
        io << "\n  " << c.fang_command_path << " [command]" if c.fang_has_available_subcommands?
        io << "\n"
      end
    end

    private def execute_command(cmd : Cling::Command, args : Array(String)) : Exception?
      init_default_help_flag(cmd)
      init_default_version_flag(cmd)

      parsed = parse_flags(cmd, args)

      if parsed.help?
        render_help(cmd)
        return nil
      end

      version = cmd.fang_version
      if version && !version.empty? && parsed.version?
        cmd.fang_stdout << "#{cmd.fang_display_name} version #{version}\n"
        return nil
      end

      unless cmd.fang_runnable?
        render_help(cmd)
        return nil
      end

      positionals = parsed.positionals
      if validator = cmd.fang_args_validator
        validator.call(cmd, positionals)
      end

      options = parsed.options
      arguments, missing_arguments, unknown_arguments = build_arguments(cmd, positionals)
      cmd.fang_positional_args = positionals

      begin
        pre_result = cmd.pre_run(arguments, options)
        raise Cling::ExitProgram.new(1) if pre_result == false

        missing_options = cmd.fang_sorted_options.select do |option|
          option.required? && !parsed.changed.includes?(option.long) && !option.has_default?
        end.map(&.long)
        unless missing_options.empty?
          cmd.on_missing_options(missing_options)
        end
        unless missing_arguments.empty?
          cmd.on_missing_arguments(missing_arguments)
        end
        unless unknown_arguments.empty?
          cmd.on_unknown_arguments(unknown_arguments)
        end

        if handler = cmd.fang_run
          handler.call(cmd, positionals, options)
        else
          cmd.run(arguments, options)
        end
        cmd.post_run(arguments, options)
        nil
      rescue ex : Cling::ExitProgram
        ex.code == 0 ? nil : ExitError.new(ex.code)
      rescue ex : Exception
        begin
          cmd.on_error(ex)
          nil
        rescue error : Cling::ExitProgram
          error.code == 0 ? nil : ExitError.new(error.code)
        rescue error : Exception
          error
        end
      end
    end

    private def parse_flags(cmd : Cling::Command, args : Array(String)) : ParsedFlags
      if cmd.fang_disable_flag_parsing?
        return ParsedFlags.new(Cling::Options.new({} of String => Cling::Option),
          Set(String).new, {} of String => Bool, args.dup)
      end

      all_options = cmd.fang_all_options
      provided = {} of String => (String | Array(String) | Bool)
      changed = Set(String).new
      bool_values = {} of String => Bool
      positionals = [] of String

      i = 0
      stop_flags = false
      while i < args.size
        arg = args[i]
        i += 1

        if stop_flags
          positionals << arg
          next
        end
        if arg == "--"
          stop_flags = true
          next
        end

        if arg.starts_with?("--") && arg.size > 2
          body = arg[2..]
          if body.starts_with?("-") || body.starts_with?("=")
            raise CommandError.new("bad flag syntax: #{arg}")
          end
          name = body
          raw_value : String? = nil
          if eq = body.index('=')
            name = body[0...eq]
            raw_value = body[(eq + 1)..]
          end
          option = all_options[name]?
          if option.nil?
            raise CommandError.new("unknown flag: --#{name}")
          end
          if option.type.none?
            if value_part = raw_value
              bool_value = parse_bool(value_part)
              if bool_value.nil?
                raise CommandError.new(
                  "invalid argument #{Fang.go_quote(value_part)} for #{Fang.go_quote("--#{name}")} flag: " \
                  "strconv.ParseBool: parsing #{Fang.go_quote(value_part)}: invalid syntax"
                )
              end
              provided[option.long] = bool_value
              bool_values[option.long] = bool_value
            else
              provided[option.long] = true
              bool_values[option.long] = true
            end
          else
            long_value = raw_value
            if long_value.nil?
              if i < args.size
                long_value = args[i]
                i += 1
              else
                raise CommandError.new("flag needs an argument: --#{name}")
              end
            end
            assign_option_value(option, long_value, provided)
          end
          changed << option.long
        elsif arg.starts_with?("-") && arg.size > 1 && arg != "-"
          shorthands = arg[1..].chars
          pos = 0
          while pos < shorthands.size
            ch = shorthands[pos]
            option = cmd.fang_find_short_option(ch)
            if option.nil?
              remainder = shorthands[pos..].join
              raise CommandError.new("unknown shorthand flag: '#{ch}' in -#{remainder}")
            end
            if option.type.none?
              if pos + 1 < shorthands.size && shorthands[pos + 1] == '='
                value_part = shorthands[(pos + 2)..].join
                bool_value = parse_bool(value_part)
                if bool_value.nil?
                  raise CommandError.new(
                    "invalid argument #{Fang.go_quote(value_part)} for #{Fang.go_quote("-#{ch}")} flag: " \
                    "strconv.ParseBool: parsing #{Fang.go_quote(value_part)}: invalid syntax"
                  )
                end
                provided[option.long] = bool_value
                bool_values[option.long] = bool_value
                pos = shorthands.size
              else
                provided[option.long] = true
                bool_values[option.long] = true
                pos += 1
              end
            else
              short_value = ""
              if pos + 1 < shorthands.size && shorthands[pos + 1] == '='
                short_value = shorthands[(pos + 2)..].join
                pos = shorthands.size
              elsif pos + 1 < shorthands.size
                short_value = shorthands[(pos + 1)..].join
                pos = shorthands.size
              elsif i < args.size
                short_value = args[i]
                i += 1
                pos = shorthands.size
              else
                remainder = shorthands[pos..].join
                raise CommandError.new("flag needs an argument: '#{ch}' in -#{remainder}")
              end
              assign_option_value(option, short_value, provided)
            end
            changed << option.long
          end
        else
          positionals << arg
        end
      end

      parsed_options = {} of String => Cling::Option
      all_options.each do |opt_name, opt|
        if provided.has_key?(opt_name)
          provided_value = provided[opt_name]
          copy = opt.dup
          copy.value = case provided_value
                       when Bool
                         Cling::Value.new(provided_value)
                       when Array(String)
                         Cling::Value.new(provided_value)
                       else
                         Cling::Value.new(provided_value)
                       end
          parsed_options[opt_name] = copy
        elsif opt.has_default?
          copy = opt.dup
          parsed_options[opt_name] = copy
        end
      end

      ParsedFlags.new(Cling::Options.new(parsed_options), changed, bool_values, positionals)
    end

    private def assign_option_value(option : Cling::Option, value : String,
                                    provided : Hash(String, String | Array(String) | Bool)) : Nil
      if option.type.multiple?
        arr = [] of String
        case existing = provided[option.long]?
        when Array(String)
          arr = existing
        end
        arr.concat(value.split(','))
        provided[option.long] = arr
      else
        provided[option.long] = value
      end
    end

    private def parse_bool(value : String) : Bool?
      case value
      when "1", "t", "T", "TRUE", "true", "True"    then true
      when "0", "f", "F", "FALSE", "false", "False" then false
      end
    end

    private def build_arguments(cmd : Cling::Command, positionals : Array(String)) : Tuple(Cling::Arguments, Array(String), Array(String))
      parsed = {} of String => Cling::Argument
      missing = [] of String
      definitions = cmd.arguments.values.to_a
      multiple_index = definitions.index { |a| a.multiple? }

      definitions.each_with_index do |arg, index|
        if arg.multiple?
          if index < positionals.size
            copy = arg.dup
            copy.value = Cling::Value.new(positionals[index..])
            parsed[arg.name] = copy
          else
            missing << arg.name if arg.required?
          end
        elsif index < positionals.size
          copy = arg.dup
          copy.value = Cling::Value.new(positionals[index])
          parsed[arg.name] = copy
        else
          missing << arg.name if arg.required?
        end
      end

      unknown = if multiple_index
                  [] of String
                else
                  if positionals.size > definitions.size
                    positionals[definitions.size..]
                  else
                    [] of String
                  end
                end

      {Cling::Arguments.new(parsed), missing, unknown}
    end
  end

  def self.build_version(settings : Settings) : String
    commit = settings.commit
    version = settings.version
    if version.empty?
      version = "unknown (built from source)"
    end
    if commit.bytesize >= SHA_LEN
      version += " (#{commit[0, SHA_LEN]})"
    end
    version
  end

  def self.execute(root : Cling::Command, *options) : Exception?
    opts = [] of Option
    options.each { |option| opts << option.as(Option) }
    run_execute(root, nil, opts)
  end

  def self.execute(root : Cling::Command, options : Array(Option)) : Exception?
    run_execute(root, nil, options)
  end

  def self.execute!(root : Cling::Command, *options) : Nil
    err = execute(root, *options)
    raise err if err
  end

  def self.execute_with_args(root : Cling::Command, args : Array(String)?, *options) : Exception?
    opts = [] of Option
    options.each { |option| opts << option.as(Option) }
    run_execute(root, args, opts)
  end

  def self.execute_with_args(root : Cling::Command, args : Array(String)?, options : Array(Option)) : Exception?
    run_execute(root, args, options)
  end

  private def self.run_execute(root : Cling::Command, args : Array(String)?, options : Array(Option)) : Exception?
    settings = Settings.new
    options.each { |option| option.apply(settings) }

    root.fang_disable_default_completion = !settings.completions?

    effective_args = args || root.args || ARGV.dup

    root.fang_version = build_version(settings) unless settings.skip_version?

    enable_virtual_terminal_processing(root.fang_stdout)
    enable_virtual_terminal_processing(root.fang_err)

    if settings.manpages?
      add_man_command(root)
    end

    if settings.completions?
      add_nushell_completion(root, effective_args)
    end

    runner = Runner.new(root, settings, effective_args)
    err = runner.run
    return nil if err.nil?
    return err if err.is_a?(ExitError)

    writer = ColorWriter.new(root.fang_err)
    styles = make_styles(must_colorscheme(settings.colorscheme))
    handler = settings.err_handler
    if handler
      handler.call(writer, styles, err)
    else
      default_error_handler(writer, styles, err)
    end
    err
  rescue ex : Exception
    ex
  end

  def self.add_man_command(root : Cling::Command) : Nil
    return if root.children.values.any? { |c| c.fang_name == "man" }
    man = Fang::Command.new(
      "man",
      use: "man",
      short: "Generates manpages",
      hidden: true,
      runnable: true
    )
    man.fang_disable_flags_in_use_line = true
    man.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { no_args(cmd, a) }
    man.fang_run = ->(_cmd : Cling::Command, _args : Array(String), _options : Cling::Options) do
      page, err = manpage_for_cobra(1_u32, root)
      raise err if err
      STDOUT << page
      nil
    end
    root.add_command(man)
  end
end
