require "cling"

# Fang extends Cling's command model with the metadata fang needs to render
# cobra-compatible help and to implement cobra's execution conventions.
class Cling::Command
  property fang_use : String? = nil
  property example : String? = nil
  property group_id : String? = nil
  property args : Array(String)? = nil
  property fang_version : String? = nil
  property fang_deprecated : String? = nil
  property fang_runnable : Bool? = nil
  property fang_args_validator : Proc(Cling::Command, Array(String), Nil)? = nil
  property? fang_disable_flags_in_use_line : Bool = false
  property? fang_disable_flag_parsing : Bool = false
  property? fang_traverse_children : Bool = false
  property? fang_disable_suggestions : Bool = false
  property? fang_disable_default_completion : Bool = false
  property? fang_disable_no_desc_flag : Bool = false
  property? fang_disable_descriptions : Bool = false
  property? fang_hidden_default_completion : Bool = false
  property fang_help_command : Cling::Command? = nil
  property fang_run : Proc(Cling::Command, Array(String), Cling::Options, Nil)? = nil
  property fang_positional_args : Array(String)? = nil

  def use : String
    @fang_use || @name
  end

  def use=(value : String)
    @fang_use = value
    first = value.split(' ').first?
    @name = first unless first.nil? || first.empty?
  end

  def fang_name : String
    use.split(' ').first? || ""
  end

  def fang_display_name : String
    fang_name
  end

  def fang_runnable? : Bool
    value = @fang_runnable
    value.nil? ? true : value
  end

  def fang_root : Cling::Command
    cmd = self
    while parent = cmd.parent
      cmd = parent
    end
    cmd
  end

  def fang_command_path : String
    if p = parent
      "#{p.fang_command_path} #{fang_display_name}"
    else
      fang_display_name
    end
  end

  def fang_use_line : String
    name = fang_name
    display = fang_display_name
    u = use.sub(name, display)
    useline = if p = parent
                "#{p.fang_command_path} #{u}"
              else
                u
              end
    return useline if fang_disable_flags_in_use_line?

    if fang_has_available_flags? && !useline.includes?("[flags]")
      useline += " [flags]"
    end
    useline
  end

  def fang_commands : Array(Cling::Command)
    children.values.sort_by!(&.fang_name)
  end

  def fang_children_without(name : String) : Array(Cling::Command)
    fang_commands.reject { |c| c.fang_name == name || c.aliases.includes?(name) }
  end

  def fang_remove_command(command : Cling::Command) : Nil
    children.reject! { |_k, v| v.same?(command) }
    command.parent = nil
  end

  def fang_add_group(id : String, title : String) : Nil
    fang_groups << {id, title}
  end

  def fang_groups : Array(Tuple(String, String))
    @fang_groups ||= [] of Tuple(String, String)
  end

  def fang_persistent_options : Hash(String, Cling::Option)
    @fang_persistent_options ||= {} of String => Cling::Option
  end

  # Adds a flag defined with Cling's Option model and returns it. This is a
  # helper for cobra-style flag definitions used by fang's tests and examples.
  def add_flag(long : String, short : Char? = nil, description : String? = nil,
               type : Cling::Option::Type = :none, default : Cling::Value::Type = nil,
               hidden : Bool = false, required : Bool = false, persistent : Bool = false) : Cling::Option
    target = persistent ? fang_persistent_options : options
    raise Cling::CommandError.new "Duplicate flag option '#{long}'" if target.has_key?(long)

    option = build_flag(long, short, description, type, default, hidden, required)
    if short
      existing = target.values.find { |o| o.short == short }
      if existing
        raise Cling::CommandError.new "Flag '#{existing.long}' already has the short option '#{short}'"
      end
    end
    target[long] = option
    option
  end

  private def build_flag(long : String, short : Char?, description : String?,
                         type : Cling::Option::Type, default : Cling::Value::Type,
                         hidden : Bool, required : Bool) : Cling::Option
    if type.none?
      option = Cling::Option.new(long, short, description, required, hidden, :none, nil)
      if !default.nil? && default != false
        option.default = default
        option.value = Cling::Value.new(default)
      end
      option
    else
      Cling::Option.new(long, short, description, required, hidden, type, default)
    end
  end

  def fang_persistent_flag(long : String, short : Char? = nil, description : String? = nil,
                           type : Cling::Option::Type = :none, default : Cling::Value::Type = nil,
                           hidden : Bool = false, required : Bool = false) : Cling::Option
    add_flag(long, short, description, type, default, hidden, required, persistent: true)
  end

  # All flags that apply to this command: its own local flags plus persistent
  # flags declared on this command or its ancestors.
  def fang_all_options : Hash(String, Cling::Option)
    chain = [] of Cling::Command
    cmd : Cling::Command? = self
    while cmd
      chain << cmd
      cmd = cmd.parent
    end

    result = {} of String => Cling::Option
    chain.reverse_each do |ancestor|
      ancestor.fang_persistent_options.each do |name, option|
        result[name] = option unless result.has_key?(name)
      end
    end
    options.each do |name, option|
      result[name] = option
    end
    fang_persistent_options.each do |name, option|
      result[name] = option unless options.has_key?(name)
    end
    result
  end

  def fang_sorted_options : Array(Cling::Option)
    all = fang_all_options
    all.keys.sort!.map { |k| all[k] }
  end

  def fang_find_long_option(name : String) : Cling::Option?
    fang_all_options[name]?
  end

  def fang_find_short_option(ch : Char) : Cling::Option?
    options.values.find { |o| o.short == ch } ||
      fang_persistent_options.values.find { |o| o.short == ch } ||
      begin
        cmd = parent
        found = nil
        while cmd && found.nil?
          found = cmd.options.values.find { |o| o.short == ch } ||
                  cmd.fang_persistent_options.values.find { |o| o.short == ch }
          cmd = cmd.parent
        end
        found
      end
  end

  def fang_has_available_flags? : Bool
    fang_all_options.values.any? { |o| !o.hidden? }
  end

  def fang_has_literal_flags? : Bool
    !options.empty? || !fang_persistent_options.empty?
  end

  def fang_has_available_subcommands? : Bool
    children.values.any? { |c| c.fang_available_command? }
  end

  def fang_available_command? : Bool
    return false if hidden?
    return false unless fang_deprecated.nil? || fang_deprecated.not_nil!.empty?
    if p = parent
      return false if p.fang_help_command.try &.same?(self)
    end
    fang_runnable? || fang_has_available_subcommands?
  end

  def fang_additional_help_topic? : Bool
    return false if fang_runnable?
    return false unless fang_deprecated.nil? || fang_deprecated.not_nil!.empty?
    return false if hidden?

    children.values.all?(&.fang_additional_help_topic?)
  end

  # Cobra's Traverse (simplified for argument lists without flags).
  def fang_traverse(args : Array(String)) : Cling::Command
    current = self
    args.each do |arg|
      next if arg.starts_with?("-")
      child = current.children.values.find { |c| c.fang_name == arg || c.aliases.includes?(arg) }
      break unless child
      current = child
    end
    current
  end

  def fang_is_subcommand?(args : Array(String), word : String) : Bool
    cmd = fang_root.fang_traverse(args)
    cmd.fang_name == word || cmd.aliases.includes?(word)
  end

  # Returns the stdout writer for this command, walking up to the root when the
  # command still uses the default stream.
  def fang_stdout : IO
    if (p = parent) && @stdout.same?(STDOUT)
      p.fang_stdout
    else
      @stdout
    end
  end

  def fang_stderr : IO
    if (p = parent) && @stderr.same?(STDERR)
      p.fang_stderr
    else
      @stderr
    end
  end

  def fang_stdin : IO
    if (p = parent) && @stdin.same?(STDIN)
      p.fang_stdin
    else
      @stdin
    end
  end

  def fang_out : IO
    fang_stdout
  end

  def fang_err : IO
    fang_stderr
  end

  def fang_write_out(text : String) : Nil
    fang_stdout << text
  end

  def fang_write_err(text : String) : Nil
    fang_stderr << text
  end
end

module Fang
  # A concrete Cling command carrying cobra-like metadata. Commands without a
  # run handler are not runnable and are rendered as additional help topics by
  # fang, matching cobra.
  class Command < Cling::Command
    getter run_block : Proc(Cling::Command, Cling::Arguments, Cling::Options, Nil)?

    def initialize(
      name : String,
      *,
      use : String? = nil,
      short : String? = nil,
      long : String? = nil,
      example : String? = nil,
      hidden : Bool = false,
      aliases : Enumerable(String)? = nil,
      group_id : String? = nil,
      runnable : Bool? = nil,
      run_block : Proc(Cling::Command, Cling::Arguments, Cling::Options, Nil)? = nil,
    )
      @init_name = name
      @init_use = use
      @init_short = short
      @init_long = long
      @init_example = example
      @init_hidden = hidden
      @init_aliases = aliases
      @init_group_id = group_id
      @init_runnable = runnable.nil? ? !run_block.nil? : runnable
      @run_block = run_block
      super()
    end

    def self.create(
      name : String,
      *,
      use : String? = nil,
      short : String? = nil,
      long : String? = nil,
      example : String? = nil,
      hidden : Bool = false,
      aliases : Enumerable(String)? = nil,
      group_id : String? = nil,
      &block : Cling::Command, Cling::Arguments, Cling::Options -> Nil
    ) : Command
      new(
        name,
        use: use,
        short: short,
        long: long,
        example: example,
        hidden: hidden,
        aliases: aliases,
        group_id: group_id,
        runnable: true,
        run_block: block
      )
    end

    def setup : Nil
      @name = @init_name
      if init_use = @init_use
        self.use = init_use
      end
      @summary = @init_short
      @description = @init_long
      self.example = @init_example
      @group_id = @init_group_id
      self.hidden = @init_hidden
      @fang_runnable = @init_runnable
      if aliases = @init_aliases
        aliases.each { |a| @aliases << a }
      end
    end

    def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
      if block = @run_block
        block.call(self, arguments, options)
      end
    end
  end
end
