require "lipgloss"
require "ultraviolet"

module Fang
  alias LightDarkColor = Lipgloss::LightDarkColor
  alias LightDarkFunc = Lipgloss::LightDarkFunc
  alias StyleColor = Lipgloss::StyleColor

  # ColorScheme describes a colorscheme.
  class ColorScheme
    property base : StyleColor
    property title : StyleColor
    property description : StyleColor
    property codeblock : StyleColor
    property program : StyleColor
    property dimmed_argument : StyleColor
    property comment : StyleColor
    property flag : StyleColor
    property flag_default : StyleColor
    property command : StyleColor
    property quoted_string : StyleColor
    property argument : StyleColor
    property help : StyleColor
    property dash : StyleColor
    property error_header : Tuple(StyleColor, StyleColor)
    property error_details : StyleColor

    def initialize(
      @base : StyleColor = nil,
      @title : StyleColor = nil,
      @description : StyleColor = nil,
      @codeblock : StyleColor = nil,
      @program : StyleColor = nil,
      @dimmed_argument : StyleColor = nil,
      @comment : StyleColor = nil,
      @flag : StyleColor = nil,
      @flag_default : StyleColor = nil,
      @command : StyleColor = nil,
      @quoted_string : StyleColor = nil,
      @argument : StyleColor = nil,
      @help : StyleColor = nil,
      @dash : StyleColor = nil,
      @error_header : Tuple(StyleColor, StyleColor) = {nil, nil},
      @error_details : StyleColor = nil,
    )
    end
  end

  private TONE_CHARCOAL = Lipgloss::Color.from_hex("#3A3943")
  private TONE_ASH      = Lipgloss::Color.from_hex("#ECEBF0")
  private TONE_CHARPLE  = Lipgloss::Color.from_hex("#6B50FF")
  private TONE_SALT     = Lipgloss::Color.from_hex("#F7F6FB")
  private TONE_MALIBU   = Lipgloss::Color.from_hex("#00A4FF")
  private TONE_GUPPY    = Lipgloss::Color.from_hex("#7272FF")
  private TONE_PONY     = Lipgloss::Color.from_hex("#FF4FBF")
  private TONE_CHEEKY   = Lipgloss::Color.from_hex("#FF79D0")
  private TONE_SQUID    = Lipgloss::Color.from_hex("#858392")
  private TONE_OYSTER   = Lipgloss::Color.from_hex("#605F6B")
  private TONE_GUAC     = Lipgloss::Color.from_hex("#12C78F")
  private TONE_SMOKE    = Lipgloss::Color.from_hex("#BFBCC8")
  private TONE_CORAL    = Lipgloss::Color.from_hex("#FF577D")
  private TONE_SALMON   = Lipgloss::Color.from_hex("#FF7F90")
  private TONE_BUTTER   = Lipgloss::Color.from_hex("#FFFAF1")
  private TONE_CHERRY   = Lipgloss::Color.from_hex("#FF388B")

  # DefaultTheme is the default colorscheme.
  #
  # Deprecated: use `DefaultColorScheme` instead.
  def self.default_theme(is_dark : Bool) : ColorScheme
    default_color_scheme(Lipgloss.light_dark(is_dark))
  end

  # DefaultColorScheme is the default colorscheme.
  def self.default_color_scheme(c : LightDarkFunc) : ColorScheme
    ColorScheme.new(
      base: c.call(TONE_CHARCOAL, TONE_ASH),
      title: TONE_CHARPLE,
      codeblock: c.call(TONE_SALT, Lipgloss::Color.from_hex("#2F2E36")),
      program: c.call(TONE_MALIBU, TONE_GUPPY),
      command: c.call(TONE_PONY, TONE_CHEEKY),
      dimmed_argument: c.call(TONE_SQUID, TONE_OYSTER),
      comment: c.call(TONE_SQUID, Lipgloss::Color.from_hex("#747282")),
      flag: c.call(Lipgloss::Color.from_hex("#0CB37F"), TONE_GUAC),
      argument: c.call(TONE_CHARCOAL, TONE_ASH),
      description: c.call(TONE_CHARCOAL, TONE_ASH),
      flag_default: c.call(TONE_SMOKE, TONE_SQUID),
      quoted_string: c.call(TONE_CORAL, TONE_SALMON),
      error_header: {TONE_BUTTER, TONE_CHERRY}
    )
  end

  # AnsiColorScheme is an ANSI colorscheme.
  def self.ansi_color_scheme(c : LightDarkFunc) : ColorScheme
    base = c.call(Lipgloss::Color::BLACK, Lipgloss::Color::WHITE)
    ColorScheme.new(
      base: base,
      title: Lipgloss::Color::BLUE,
      description: base,
      comment: c.call(Lipgloss::Color::BRIGHT_WHITE, Lipgloss::Color::BRIGHT_BLACK),
      flag: Lipgloss::Color::MAGENTA,
      flag_default: Lipgloss::Color::BRIGHT_MAGENTA,
      command: Lipgloss::Color::CYAN,
      quoted_string: Lipgloss::Color::GREEN,
      argument: base,
      help: base,
      dash: base,
      error_header: {Lipgloss::Color::BLACK, Lipgloss::Color::RED},
      error_details: Lipgloss::Color::RED
    )
  end

  # Styles represents all the styles used.
  struct Styles
    property text : Lipgloss::Style
    property title : Lipgloss::Style
    property span : Lipgloss::Style
    property error_header : Lipgloss::Style
    property error_text : Lipgloss::Style
    property flag_description : Lipgloss::Style
    property flag_default : Lipgloss::Style
    property codeblock : Codeblock
    property program : Program

    def initialize(
      @text : Lipgloss::Style = Lipgloss::Style.new,
      @title : Lipgloss::Style = Lipgloss::Style.new,
      @span : Lipgloss::Style = Lipgloss::Style.new,
      @error_header : Lipgloss::Style = Lipgloss::Style.new,
      @error_text : Lipgloss::Style = Lipgloss::Style.new,
      @flag_description : Lipgloss::Style = Lipgloss::Style.new,
      @flag_default : Lipgloss::Style = Lipgloss::Style.new,
      @codeblock : Codeblock = Codeblock.new,
      @program : Program = Program.new,
    )
    end
  end

  # Codeblock styles.
  struct Codeblock
    property base : Lipgloss::Style
    property program : Program
    property text : Lipgloss::Style
    property comment : Lipgloss::Style

    def initialize(
      @base : Lipgloss::Style = Lipgloss::Style.new,
      @program : Program = Program.new,
      @text : Lipgloss::Style = Lipgloss::Style.new,
      @comment : Lipgloss::Style = Lipgloss::Style.new,
    )
    end
  end

  # Program name, args, flags, styling.
  struct Program
    property name : Lipgloss::Style
    property command : Lipgloss::Style
    property flag : Lipgloss::Style
    property argument : Lipgloss::Style
    property dimmed_argument : Lipgloss::Style
    property quoted_string : Lipgloss::Style

    def initialize(
      @name : Lipgloss::Style = Lipgloss::Style.new,
      @command : Lipgloss::Style = Lipgloss::Style.new,
      @flag : Lipgloss::Style = Lipgloss::Style.new,
      @argument : Lipgloss::Style = Lipgloss::Style.new,
      @dimmed_argument : Lipgloss::Style = Lipgloss::Style.new,
      @quoted_string : Lipgloss::Style = Lipgloss::Style.new,
    )
    end
  end

  # Title-cases the first word, preserving surrounding whitespace.
  def self.title_first_word(s : String) : String
    chars = s.chars
    start = 0
    while start < chars.size && chars[start].whitespace?
      start += 1
    end
    return s if start >= chars.size

    finish = start
    while finish < chars.size && !chars[finish].whitespace?
      finish += 1
    end

    first_word = title_case_word(chars[start...finish].join)
    String.build do |io|
      io << chars[0...start].join
      io << first_word
      io << chars[finish..].join
    end
  end

  # Compatibility layer over Crystal's String#capitalize: Go's
  # cases.Title(AmericanEnglish) title-cases the first cased character of each
  # word boundary segment, while capitalizing everything else down.
  def self.title_case_word(word : String) : String
    String.build do |io|
      run = String::Builder.new
      flush = -> do
        unless run.empty?
          io << title_case_run(run.to_s)
          run = String::Builder.new
        end
      end
      word.each_char do |c|
        if title_word_boundary?(c)
          flush.call
          io << c
        else
          run << c
        end
      end
      flush.call
    end
  end

  private def self.title_word_boundary?(c : Char) : Bool
    !(c.letter? || c.number? || c == '\'' || c == '.' || c == ':' || c == '_')
  end

  private def self.title_case_run(run : String) : String
    chars = run.chars
    start = chars.index { |c| c.letter? }
    return run unless start
    chars[0...start].join + chars[start..].join.capitalize
  end

  def self.must_colorscheme(cs : ColorSchemeFunc) : ColorScheme
    is_dark = false
    if Fang.stdout_is_terminal?
      is_dark = with_raw_terminal do
        Lipgloss.has_dark_background(STDIN, STDOUT)
      end
    end
    cs.call(Lipgloss.light_dark(is_dark))
  end

  # Lipgloss's background-color query expects the terminal input in raw mode
  # so the terminal reply is not echoed back to the screen as escape sequences.
  private def self.with_raw_terminal(&block : -> Bool) : Bool
    console = Ultraviolet::Console.new_console(STDIN, STDOUT)
    raw = false
    begin
      console.make_raw
      raw = true
    rescue
      raw = false
    end
    begin
      block.call
    ensure
      if raw
        begin
          console.restore
        rescue
        end
      end
    end
  end

  def self.make_styles(cs : ColorScheme) : Styles
    title_first = ->(s : String) { Fang.title_first_word(s) }
    codeblock_bg = cs.codeblock

    Styles.new(
      text: Lipgloss::Style.new.foreground(cs.base),
      title: Lipgloss::Style.new
        .bold
        .foreground(cs.title)
        .transform(->(s : String) { s.upcase })
        .padding(1, 0)
        .margin(0, 2),
      flag_description: Lipgloss::Style.new
        .foreground(cs.description)
        .transform(title_first),
      flag_default: Lipgloss::Style.new.foreground(cs.flag_default),
      codeblock: Codeblock.new(
        base: Lipgloss::Style.new
          .background(codeblock_bg)
          .foreground(cs.base)
          .margin_left(2)
          .padding(1, 2),
        text: Lipgloss::Style.new.background(codeblock_bg),
        comment: Lipgloss::Style.new
          .background(codeblock_bg)
          .foreground(cs.comment),
        program: Program.new(
          name: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.program),
          flag: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.flag),
          argument: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.argument),
          dimmed_argument: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.dimmed_argument),
          command: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.command),
          quoted_string: Lipgloss::Style.new.background(codeblock_bg).foreground(cs.quoted_string)
        )
      ),
      program: Program.new(
        name: Lipgloss::Style.new.foreground(cs.program),
        argument: Lipgloss::Style.new.foreground(cs.argument),
        dimmed_argument: Lipgloss::Style.new.foreground(cs.dimmed_argument),
        flag: Lipgloss::Style.new.foreground(cs.flag),
        command: Lipgloss::Style.new.foreground(cs.command),
        quoted_string: Lipgloss::Style.new.foreground(cs.quoted_string)
      ),
      span: Lipgloss::Style.new.background(codeblock_bg),
      error_text: Lipgloss::Style.new
        .margin_left(2)
        .width(Fang.width - 4)
        .transform(title_first),
      error_header: Lipgloss::Style.new
        .foreground(cs.error_header[0])
        .background(cs.error_header[1])
        .bold
        .padding(0, 1)
        .margin(1)
        .margin_left(2)
        .set_string("ERROR")
    )
  end
end
