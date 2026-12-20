require "colorprofile"
require "ansi"

module Fang
  # An IO wrapper that downsamples ANSI color sequences according to the
  # detected terminal color profile, mirroring fang's use of
  # colorprofile.NewWriter.
  class ColorWriter < IO
    getter forward : IO
    getter profile : Colorprofile::Profile

    def initialize(@forward : IO, profile : Colorprofile::Profile? = nil)
      @profile = profile || Colorprofile.detect(@forward, Fang.environ)
      @writer = Colorprofile::Writer.new(@forward, @profile)
    end

    def write(slice : Bytes) : Nil
      @writer.write(slice)
    end

    def read(slice : Bytes) : Int32
      raise IO::Error.new "read not supported"
    end
  end

  def self.environ : Array(String)
    ENV.map { |k, v| "#{k}=#{v}" }
  end

  def self.new_color_writer(io : IO) : ColorWriter
    ColorWriter.new(io)
  end

  # Enables VT processing on Windows in the Go implementation. On other
  # platforms (and in this Crystal port) it is a no-op.
  def self.enable_virtual_terminal_processing(io : IO) : Nil
  end
end
