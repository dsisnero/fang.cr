require "cling"
require "./command"

module Fang
  # Port of github.com/muesli/roff's Document used to render fang's man pages.
  class RoffDocument
    getter buffer : String = ""

    private def writef(text : String) : Nil
      if @buffer.ends_with?("\n") && text.starts_with?("\n")
        text = text[1..]
      end
      @buffer += text
    end

    private def writelnf(text : String) : Nil
      writef(text + "\n")
    end

    def heading(section : UInt32, title : String, description : String, ts : Time) : Nil
      writef(".TH #{title.upcase} #{section} \"#{ts.to_s("%Y-%m-%d")}\" \"#{title}\" \"#{description}\"")
    end

    def paragraph : Nil
      writelnf("\n.PP")
    end

    def indent(n : Int32) : Nil
      if n >= 0
        writelnf("\n.RS #{n}")
      else
        writelnf("\n.RS")
      end
    end

    def indent_end : Nil
      writelnf("\n.RE")
    end

    def tagged_paragraph(indentation : Int32) : Nil
      if indentation >= 0
        writelnf("\n.TP #{indentation}")
      else
        writelnf("\n.TP")
      end
    end

    def list(text : String) : Nil
      writelnf("\n.IP \\(bu 3\n#{Fang.roff_escape_text(text.strip)}")
    end

    def section(text : String) : Nil
      writelnf("\n.SH #{text.upcase}")
    end

    def end_section : Nil
      writelnf("")
    end

    def text(text : String) : Nil
      in_list = false
      text.split('\n').each_with_index do |line, i|
        paragraph if i > 0 && !in_list
        if line.starts_with?("*")
          unless in_list
            indent(-1)
            in_list = true
          end
          list(line[1..])
        else
          if in_list
            indent_end
            in_list = false
          end
          writef(Fang.roff_escape_text(line))
        end
      end
    end

    def text_bold(text : String) : Nil
      writef("\\fB")
      self.text(text)
      writef("\\fP")
    end

    def text_italic(text : String) : Nil
      writef("\\fI")
      self.text(text)
      writef("\\fP")
    end

    def to_s(io : IO) : Nil
      io << @buffer
    end

    def string : String
      @buffer
    end
  end

  def self.roff_escape_text(s : String) : String
    s.gsub("\\", "\\e").gsub(".", "\\&.")
  end

  class MangoCommand
    property name : String
    property short : String
    property usage : String
    property example : String
    getter flags : Hash(String, MangofFlag)
    getter commands : Hash(String, MangoCommand)

    def initialize(@name : String, @short : String = "", @usage : String = "")
      @example = ""
      @flags = {} of String => MangofFlag
      @commands = {} of String => MangoCommand
    end

    def add_flag(flag : MangofFlag) : String?
      return "duplicate flag: #{flag.name}" if @flags.has_key?(flag.name)
      @flags[flag.name] = flag
      nil
    end

    def add_command(cmd : MangoCommand) : String?
      return "duplicate command: #{cmd.name}" if @commands.has_key?(cmd.name)
      @commands[cmd.name] = cmd
      nil
    end
  end

  struct MangofFlag
    getter name : String
    getter short : String
    getter usage : String
    getter? pflag : Bool

    def initialize(@name : String, @short : String = "", @usage : String = "", @pflag : Bool = false)
    end
  end

  class MangoManPage
    property root : MangoCommand
    getter sections : Array(Tuple(String, String)) = [] of Tuple(String, String)
    getter section : UInt32
    getter description : String
    property long_description : String = ""

    def initialize(@section : UInt32, title : String, @description : String)
      @root = MangoCommand.new(title, "", "")
    end

    def with_long_description(desc : String) : self
      @long_description = desc
      self
    end

    def with_section(name : String, text : String) : self
      @sections << {name, text}
      self
    end

    def build(w : RoffDocument) : String
      w.heading(@section, @root.name, @description, Time.local)
      w.section("Name")
      w.text("#{@root.name} - #{@description}")
      w.section("Synopsis")
      w.text_bold(@root.name)
      w.text(" [")
      w.text_italic("options...")
      w.text("] [")
      w.text_italic("argument...")
      w.text("]")
      w.section("Description")
      w.text(@long_description)
      build_command(w, @root)
      @sections.each do |name, text|
        w.section(name)
        w.text(text)
      end
      w.string
    end

    private def build_command(w : RoffDocument, c : MangoCommand) : Nil
      if !c.flags.empty?
        if c.name == @root.name
          w.section("Options")
          w.tagged_paragraph(-1)
        else
          w.tagged_paragraph(-1)
          w.text_bold("OPTIONS")
          w.indent(4)
        end
        keys = c.flags.keys.sort!
        keys.each_with_index do |key, i|
          opt = c.flags[key]
          w.tagged_paragraph(-1) if i > 0
          prefix = opt.pflag? ? "--" : "-"
          if !opt.short.empty?
            w.text_bold("-#{opt.short}, #{prefix}#{opt.name}")
          else
            w.text_bold(prefix + opt.name)
          end
          w.end_section
          w.text(opt.usage.gsub("\n", " "))
        end
        w.indent_end if c.name != @root.name
      end

      if !c.commands.empty?
        if c.name == @root.name
          w.section("Commands")
          w.tagged_paragraph(-1)
        else
          w.tagged_paragraph(-1)
          w.text_bold("COMMANDS")
          w.indent(4)
        end
        keys = c.commands.keys.sort!
        keys.each_with_index do |key, i|
          opt = c.commands[key]
          w.tagged_paragraph(-1) if i > 0
          w.text_bold(opt.name)
          if !opt.usage.empty?
            w.text(opt.usage.sub(opt.name, ""))
          end
          w.indent(4)
          w.text(opt.short.gsub("\n", " "))
          w.indent_end
          build_command(w, opt)
        end
        w.indent_end if c.name != @root.name
      end

      if !c.example.empty?
        if c.name == @root.name
          w.section("Examples")
          w.tagged_paragraph(-1)
        else
          w.tagged_paragraph(-1)
          w.text_bold("EXAMPLES")
          w.indent(4)
        end
        w.text(c.example)
        if c.name == @root.name
          w.end_section
        else
          w.indent_end
        end
      end
    end
  end

  def self.manpage_for_cobra(section : UInt32, root : Cling::Command) : Tuple(String, Exception?)
    page = MangoManPage.new(section, root.fang_name, root.summary || "")
    page.long_description = root.description || ""
    begin
      err = add_man_command_tree(page, root, nil)
      return {"", CommandError.new(err)} if err
      doc = RoffDocument.new
      {page.build(doc), nil}
    rescue ex : Exception
      {"", ex}
    end
  end

  private def self.add_man_command_tree(page : MangoManPage, c : Cling::Command, parent : MangoCommand?) : String?
    item = if parent.nil?
             root = MangoCommand.new(c.fang_name, "", "")
             root.example = c.example || ""
             page.root = root
             root
           else
             child = MangoCommand.new(c.fang_name, c.summary || "", c.use)
             child.example = c.example || ""
             if err = parent.add_command(child)
               return err
             end
             child
           end

    c.fang_commands.each do |sub|
      next if sub.hidden?
      if err = add_man_command_tree(page, sub, item)
        return err
      end
    end

    c.fang_sorted_options.each do |flag|
      err = item.add_flag(MangofFlag.new(
        name: flag.long,
        short: flag.short.try(&.to_s) || "",
        usage: flag.description || "",
        pflag: true
      ))
      # mango-cobra ignores duplicate flag errors
    end
    nil
  end
end
