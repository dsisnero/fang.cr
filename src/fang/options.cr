require "cling"
require "./theme"

module Fang
  # A custom help section rendered after fang's built-in sections.
  struct HelpSection
    property title : String
    property items : Array(HelpItem)
    property text : String

    def initialize(@title : String, @items : Array(HelpItem) = [] of HelpItem, @text : String = "")
    end
  end

  # A single name/description row in a HelpSection.
  struct HelpItem
    property name : String
    property description : String

    def initialize(@name : String, @description : String)
    end
  end

  alias ErrorHandler = Proc(IO, Styles, Exception, Nil)
  alias HelpSectionsFunc = Proc(Cling::Command, Array(HelpSection))
  alias ColorSchemeFunc = Proc(LightDarkFunc, ColorScheme)

  # Internal settings configured by the option constructors.
  class Settings
    property? completions : Bool = true
    property? manpages : Bool = true
    property? skip_version : Bool = false
    property version : String = ""
    property commit : String = ""
    property colorscheme : ColorSchemeFunc = ->(ld : LightDarkFunc) { Fang.default_color_scheme(ld) }
    property err_handler : ErrorHandler? = nil
    property help_sections : HelpSectionsFunc? = nil
    property signals : Array(Signal) = [] of Signal

    def initialize
      @err_handler = ->(w : IO, styles : Styles, err : Exception) do
        Fang.default_error_handler(w, styles, err)
      end
    end
  end

  # An option changes fang settings.
  class Option
    getter apply_proc : Proc(Settings, Nil)

    def initialize(&@apply_proc : Settings -> Nil)
    end

    def apply(settings : Settings) : Nil
      @apply_proc.call(settings)
    end
  end

  # Disables completions.
  def self.without_completions : Option
    Option.new do |s|
      s.completions = false
    end
  end

  # Disables man pages.
  def self.without_manpage : Option
    Option.new do |s|
      s.manpages = false
    end
  end

  # Sets a function that returns the colorscheme.
  def self.with_color_scheme_func(cs : ColorSchemeFunc) : Option
    Option.new do |s|
      s.colorscheme = cs
    end
  end

  # Sets the colorscheme.
  #
  # Deprecated: use `with_color_scheme_func` instead.
  def self.with_theme(theme : ColorScheme) : Option
    Option.new do |s|
      s.colorscheme = ->(_ld : LightDarkFunc) { theme }
    end
  end

  # Sets the version.
  def self.with_version(version : String) : Option
    Option.new do |s|
      s.version = version
    end
  end

  # Skips the `-v`/`--version` functionality.
  def self.without_version : Option
    Option.new do |s|
      s.skip_version = true
    end
  end

  # Sets the commit SHA.
  def self.with_commit(commit : String) : Option
    Option.new do |s|
      s.commit = commit
    end
  end

  # Sets the error handler.
  def self.with_error_handler(handler : ErrorHandler) : Option
    Option.new do |s|
      s.err_handler = handler
    end
  end

  # Sets a function that adds custom sections after fang's help output.
  def self.with_help_sections(fn : HelpSectionsFunc) : Option
    Option.new do |s|
      s.help_sections = fn
    end
  end

  # Sets the signals that should interrupt the execution of the program.
  def self.with_notify_signal(*signals : Signal) : Option
    Option.new do |s|
      s.signals = signals.to_a
    end
  end
end
