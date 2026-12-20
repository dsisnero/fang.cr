module Fang
  # Base class for fang command errors.
  class Error < Exception
  end

  # An error raised while executing a command; mirrors the Go error returned by
  # fang.Execute.
  class CommandError < Error
  end

  # Signals that a command asked to exit with a non-zero status through Cling's
  # exit_program.
  class ExitError < Error
    getter code : Int32

    def initialize(@code : Int32)
      super "exit status #{@code}"
    end
  end
end
