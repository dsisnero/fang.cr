require "lipgloss"
require "ansi"
require "colorprofile"
require "cling"
require "./theme"
require "./writer"
require "./command"

module Fang
  SHA_LEN   =  7
  MIN_SPACE = 10
  SHORT_PAD =  2
  LONG_PAD  =  4

  {% if flag?(:darwin) || flag?(:freebsd) || flag?(:openbsd) || flag?(:netbsd) %}
    private TIOCGWINSZ = 0x40087468_u64
  {% elsif flag?(:linux) %}
    private TIOCGWINSZ = 0x5413_u64
  {% else %}
    private TIOCGWINSZ = 0_u64
  {% end %}

  @@width : Int32? = nil

  def self.width : Int32
    value = @@width
    return value unless value.nil?

    value = compute_width
    @@width = value
    value
  end

  def self.reset_width : Nil
    @@width = nil
  end

  def self.compute_width : Int32
    test_width = ENV["__FANG_TEST_WIDTH"]?
    if test_width && !test_width.empty?
      return test_width.to_i?
        .try(&.to_i32) || 0
    end

    if w = terminal_width
      return w < 120 ? w : 120
    end
    120
  end

  private def self.terminal_width : Int32?
    {% unless flag?(:win32) %}
      ws = uninitialized LibC::Winsize
      if LibC.ioctl(STDOUT.as(IO::FileDescriptor).fd, TIOCGWINSZ, pointerof(ws).as(Void*)) == 0
        return ws.ws_col.to_i32
      end
    {% end %}
    nil
  end

  def self.stdout_is_terminal? : Bool
    STDOUT.tty?
  end

  def self.help_fn(c : Cling::Command, w : IO, styles : Styles, sections_fn : HelpSectionsFunc?) : Nil
    long_short = long_or_short(c)
    write_long_short(w, styles, long_short)
    usage = style_usage(c, styles.codeblock.program, true)
    examples = style_examples(c, styles)

    padding = styles.codeblock.base.get_horizontal_padding
    block_width = Lipgloss::Text.width(usage)
    examples.each do |ex|
      width = Lipgloss::Text.width(ex)
      block_width = width if width > block_width
    end
    block_width = Math.min(width - padding, block_width + padding)
    block_style = styles.codeblock.base.width(block_width)

    profile = w.is_a?(ColorWriter) ? w.profile : Colorprofile.detect(w, Fang.environ)
    if profile.value <= Colorprofile::Profile::ASCII.value || block_style.get_background.is_a?(Lipgloss::NoColor)
      block_style = block_style.padding_top(0).padding_bottom(0)
    end

    w.puts styles.title.render("usage")
    w.puts block_style.render(usage)
    if !examples.empty?
      cw = block_style.get_width - block_style.get_horizontal_padding
      w.puts styles.title.render("examples")
      examples = examples.map do |example|
        if Lipgloss::Text.width(example) > cw
          Ansi.truncate(example, cw, "…")
        else
          example
        end
      end
      w.puts block_style.render(examples.join("\n"))
    end

    groups, group_keys = eval_groups(c)
    cmds, cmd_keys = eval_cmds(c, styles)
    topics, topic_keys = eval_help_topics(c, styles)
    flags, flag_keys = eval_flags(c, styles)

    sections = sections_fn ? sections_fn.call(c) : [] of HelpSection
    section_keys = [] of Array(String)
    sections.each do |section|
      keys = [] of String
      section.items.each do |item|
        keys << styles.program.flag.render(item.name)
      end
      section_keys << keys
    end
    space = calculate_space([cmd_keys, topic_keys, flag_keys] + section_keys)

    group_keys.each do |group_id|
      group = cmds[group_id]?
      next if group.nil? || group.empty?
      items = [] of Tuple(String, String)
      cmd_keys.each do |k|
        help = group[k]?
        items << {k, help} unless help.nil?
      end
      render_group(w, styles, space, groups[group_id], items)
    end

    if !flags.empty?
      items = flag_keys.map { |k| {k, flags[k]} }
      render_group(w, styles, space, "flags", items)
    end

    if !topics.empty?
      items = topic_keys.map { |k| {k, topics[k]} }
      render_group(w, styles, space, "additional help topics", items)
    end

    sections.each_with_index do |section, i|
      next if section.items.empty? && section.text.empty?
      if !section.items.empty?
        items = [] of Tuple(String, String)
        section.items.each_with_index do |item, j|
          items << {section_keys[i][j], styles.flag_description.render(item.description)}
        end
        render_group(w, styles, space, section.title, items)
      else
        w.puts styles.title.render(section.title)
      end
      if !section.text.empty?
        w.puts styles.text.width(width).padding_left(LONG_PAD).render(section.text)
      end
    end

    w.puts
  end

  def self.long_or_short(c : Cling::Command) : String
    long = c.description
    return long if long && !long.empty?
    c.summary || ""
  end

  def self.write_long_short(w : IO, styles : Styles, long_short : String) : Nil
    return if long_short.empty?
    w.puts
    w.puts styles.text.width(width).padding_left(SHORT_PAD).render(long_short)
  end

  def self.style_usage(c : Cling::Command, styles : Program, complete : Bool) : String
    u = c.use
    u = c.fang_use_line if complete
    has_args = u.includes?("[args]")
    has_flags = u.includes?("[flags]") || u.includes?("[--flags]") ||
                c.fang_has_literal_flags? || c.fang_has_available_flags?
    has_commands = u.includes?("[command]") || c.fang_has_available_subcommands?

    ["[args]", "[flags]", "[--flags]", "[command]"].each do |k|
      u = u.gsub(k, "")
    end

    words = usage_words(u)
    path_len = words.index { |w| is_bracketed(w) } || words.size
    path = words[0...path_len]
    other_args = words[path_len..]

    use_line = [] of String
    if complete
      use_line << styles.name.render(path[0]? || "")
      if path.size > 1
        use_line << styles.command.render(" " + path[1..].join(" "))
      end
    else
      use_line << styles.command.render(path.join(" "))
    end
    if has_commands
      use_line << styles.dimmed_argument.render(" [command]")
    end
    if has_args
      use_line << styles.dimmed_argument.render(" [args]")
    end
    other_args.each do |arg|
      style = is_bracketed(arg) ? styles.dimmed_argument : styles.command
      use_line << style.render(" " + arg)
    end
    if has_flags
      use_line << styles.dimmed_argument.render(" [--flags]")
    end
    Lipgloss.join_horizontal(Lipgloss::Position::Left, use_line)
  end

  # Splits a use line into words, keeping each bracketed group (nested or not)
  # as a single word.
  def self.usage_words(u : String) : Array(String)
    words = [] of String
    depth = 0
    u.split.each do |f|
      if depth > 0
        words[words.size - 1] += " " + f
      else
        words << f
      end
      depth += f.count("[") - f.count("]")
    end
    words
  end

  def self.is_bracketed(word : String) : Bool
    word.starts_with?("[")
  end

  # Styles both the command's Example and Use data for examples output.
  def self.style_examples(c : Cling::Command, styles : Styles) : Array(String)
    example = c.example
    return [] of String if example.nil? || example.empty?

    usage = [] of String
    examples = example.split('\n')
    indent = false
    examples.each_with_index do |raw_line, i|
      line = raw_line.strip
      next if (i == 0 || i == examples.size - 1) && line.empty?
      s = style_example(c, line, indent, styles.codeblock)
      usage << s
      indent = line.size > 1 && (line[-1] == '\\' || line[-1] == '|')
    end
    usage
  end

  def self.style_example(c : Cling::Command, line : String, indent : Bool, styles : Codeblock) : String
    if line.starts_with?("# ")
      return Lipgloss.join_horizontal(Lipgloss::Position::Left, styles.comment.render(line))
    end

    is_quoted_string = false
    found_program_name = false
    is_redirecting = false
    program_name = c.fang_root.fang_name
    args = line.split
    clean_args = [] of String

    args.each_with_index do |arg, i|
      is_quote_start = !arg.empty? && (arg[0] == '"' || arg[0] == '\'')
      is_quote_end = !arg.empty? && (arg[-1] == '"' || arg[-1] == '\'')
      is_flag = !arg.empty? && arg[0] == '-'

      if i == 0
        args[i] = ""
        if indent
          args[i] = styles.program.dimmed_argument.render("  ")
          indent = false
        end
      else
        args[i] = styles.program.dimmed_argument.render(" ")
      end

      if is_redirecting
        args[i] += styles.program.dimmed_argument.render(arg)
        is_redirecting = false
        next
      end

      case arg
      when "\\"
        if i == args.size - 1
          args[i] += styles.program.dimmed_argument.render(arg)
          next
        end
      when "|", "||", "-", "&", "&&"
        args[i] += styles.program.dimmed_argument.render(arg)
        next
      end

      if is_redirect(arg)
        args[i] += styles.program.dimmed_argument.render(arg)
        is_redirecting = true
        next
      end

      if !found_program_name
        if is_quoted_string
          args[i] += styles.program.quoted_string.render(arg)
          is_quoted_string = !is_quote_end
          next
        end
        if idx = arg.index('=')
          left = arg[0...idx]
          right = arg[(idx + 1)..]
          args[i] += styles.program.flag.render(left + "=")
          if !right.empty? && right[0] == '"'
            is_quoted_string = true
            args[i] += styles.program.quoted_string.render(right)
            next
          end
          args[i] += styles.program.argument.render(right)
          next
        end

        if arg == program_name || c.fang_root.aliases.includes?(arg)
          args[i] += styles.program.name.render(arg)
          found_program_name = true
          next
        end
      end

      if !is_quote_start && !is_quoted_string && !is_flag
        clean_args << arg
      end

      if !is_quote_start && !is_flag && c.fang_is_subcommand?(clean_args, arg)
        args[i] += styles.program.command.render(arg)
        next
      end

      is_quoted_string = is_quoted_string || is_quote_start
      if is_quoted_string
        args[i] += styles.program.quoted_string.render(arg)
        is_quoted_string = !is_quote_end
        next
      end

      if is_flag
        if idx = arg.index('=')
          name = arg[0...idx]
          value = arg[(idx + 1)..]
          args[i] += Lipgloss.join_horizontal(
            Lipgloss::Position::Left,
            styles.program.flag.render(name + "="),
            styles.program.argument.render(value)
          )
          next
        end
        args[i] += Lipgloss.join_horizontal(
          Lipgloss::Position::Left,
          styles.program.flag.render(arg)
        )
        next
      end

      args[i] += styles.program.argument.render(arg)
    end

    Lipgloss.join_horizontal(Lipgloss::Position::Left, args)
  end

  def self.eval_flags(c : Cling::Command, styles : Styles) : {Hash(String, String), Array(String)}
    flags = {} of String => String
    keys = [] of String

    c.fang_sorted_options.each do |f|
      next if f.hidden?

      key = if short = f.short
              styles.program.flag.render("-#{short} --#{f.long}")
            else
              styles.program.flag.render("--#{f.long}")
            end

      usage = f.description || ""
      first_style = styles.flag_description
      no_transform = first_style.dup
      no_transform = no_transform.unset_transform
      help_lines = [] of String
      usage.split('\n').each_with_index do |line, i|
        if line.empty?
          help_lines << ""
          next
        end
        if i > 0
          help_lines << no_transform.render(line)
        else
          help_lines << first_style.render(line)
        end
      end
      help = help_lines.join("\n")

      def_value = f.fang_def_value
      if !def_value.empty? && def_value != "false" && def_value != "0" && def_value != "[]"
        help += styles.flag_default.render(" (#{def_value})")
      end

      flags[key] = help
      keys << key
    end

    {flags, keys}
  end

  def self.eval_cmds(c : Cling::Command, styles : Styles) : {Hash(String, Hash(String, String)), Array(String)}
    keys = [] of String
    cmds = {} of String => Hash(String, String)
    c.fang_commands.each do |sc|
      next if sc.hidden? || sc.fang_additional_help_topic?
      group_id = sc.group_id || ""
      cmds[group_id] ||= {} of String => String
      key = style_usage(sc, styles.program, false)
      help = styles.flag_description.render(sc.summary || "")
      cmds[group_id][key] = help
      keys << key
    end
    {cmds, keys}
  end

  def self.eval_help_topics(c : Cling::Command, styles : Styles) : {Hash(String, String), Array(String)}
    topics = {} of String => String
    keys = [] of String
    c.fang_commands.each do |sc|
      next unless sc.fang_additional_help_topic?
      key = style_usage(sc, styles.program, false)
      topics[key] = styles.flag_description.render(sc.summary || "")
      keys << key
    end
    {topics, keys}
  end

  def self.eval_groups(c : Cling::Command) : {Hash(String, String), Array(String)}
    ids = [""]
    groups = {"" => "commands"}
    c.fang_groups.each do |id, title|
      groups[id] = title
      ids << id
    end
    {groups, ids}
  end

  def self.render_group(w : IO, styles : Styles, space : Int32, name : String,
                        items : Array(Tuple(String, String))) : Nil
    w.puts styles.title.render(name)
    items.each do |key, help|
      w.puts Lipgloss.join_horizontal(
        Lipgloss::Position::Left,
        Lipgloss::Style.new.padding_left(LONG_PAD).render(key),
        " " * (space - Lipgloss::Text.width(key)),
        help
      )
    end
  end

  def self.calculate_space(keys_groups : Array(Array(String))) : Int32
    space_between = 2
    space = MIN_SPACE
    keys_groups.each do |keys|
      keys.each do |k|
        candidate = Lipgloss::Text.width(k) + space_between
        space = candidate if candidate > space
      end
    end
    space
  end

  def self.redirect_prefixes : Array(String)
    [">", "<", "&>", "2>", "1>", ">>", "2>>"]
  end

  def self.is_redirect(s : String) : Bool
    redirect_prefixes.any? { |p| s.starts_with?(p) }
  end
end

class Cling::Option
  def fang_def_value : String
    default = @default
    if default.nil?
      return "false" if type.none?
      return ""
    end

    case default
    when Bool
      default ? "true" : "false"
    when Int64, Int32, Int16, Int8, UInt64, UInt32, UInt16, UInt8
      default.to_s
    when Float64, Float32
      value = default.to_f64
      if value.finite? && value == value.trunc && value.abs < 1e15
        value.to_i64.to_s
      else
        value.to_s
      end
    when Array(String)
      "[" + default.join(",") + "]"
    else
      default.to_s
    end
  end
end
