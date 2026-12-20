require "lipgloss"
require "./theme"

module Fang
  # Default implementation of fang's error handler.
  def self.default_error_handler(w : IO, styles : Styles, err : Exception) : Nil
    if w.is_a?(IO::FileDescriptor) && !w.tty?
      w.puts(error_message(err))
      return
    end

    w.puts styles.error_header.render
    w.puts styles.error_text.render(error_message(err) + ".")
    w.puts
    if is_usage_error(err)
      error_text = styles.error_text
      try_style = error_text.dup
      try_style = try_style.unset_width
      rest_style = error_text.dup
      rest_style = rest_style.unset_width
      rest_style = rest_style.unset_margins
      rest_style = rest_style.unset_transform
      w.puts Lipgloss.join_horizontal(
        Lipgloss::Position::Left,
        try_style.render("Try"),
        styles.program.flag.render(" --help "),
        rest_style.render("for usage.")
      )
      w.puts
    end
  end

  def self.error_message(err : Exception) : String
    message = err.message
    message.nil? ? err.to_s : message
  end

  # Detects usage errors using the same prefixes as fang/cobra.
  def self.is_usage_error(err : Exception) : Bool
    s = error_message(err)
    ["flag needs an argument:", "unknown flag:", "unknown shorthand flag:",
     "unknown command", "invalid argument"].any? { |prefix| s.starts_with?(prefix) }
  end
end
