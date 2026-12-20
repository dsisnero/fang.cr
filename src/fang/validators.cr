require "./command"
require "./errors"

module Fang
  # Argument validators mirroring cobra's positional argument helpers.
  def self.no_args(cmd : Cling::Command, args : Array(String)) : Nil
    return if args.empty?
    raise CommandError.new("unknown command #{go_quote(args[0])} for #{go_quote(cmd.fang_command_path)}")
  end

  def self.arbitrary_args(cmd : Cling::Command, args : Array(String)) : Nil
  end

  def self.minimum_n_args(n : Int32) : Proc(Cling::Command, Array(String), Nil)
    ->(_cmd : Cling::Command, args : Array(String)) do
      if args.size < n
        raise CommandError.new("requires at least #{n} arg(s), only received #{args.size}")
      end
      nil
    end
  end

  def self.maximum_n_args(n : Int32) : Proc(Cling::Command, Array(String), Nil)
    ->(_cmd : Cling::Command, args : Array(String)) do
      if args.size > n
        raise CommandError.new("accepts at most #{n} arg(s), received #{args.size}")
      end
      nil
    end
  end

  def self.exact_args(n : Int32) : Proc(Cling::Command, Array(String), Nil)
    ->(_cmd : Cling::Command, args : Array(String)) do
      if args.size != n
        raise CommandError.new("accepts #{n} arg(s), received #{args.size}")
      end
      nil
    end
  end

  def self.range_args(min : Int32, max : Int32) : Proc(Cling::Command, Array(String), Nil)
    ->(_cmd : Cling::Command, args : Array(String)) do
      if args.size < min || args.size > max
        raise CommandError.new("accepts between #{min} and #{max} arg(s), received #{args.size}")
      end
      nil
    end
  end

  def self.go_quote(value : String) : String
    "\"" + value.gsub("\\", "\\\\").gsub("\"", "\\\"") + "\""
  end
end
