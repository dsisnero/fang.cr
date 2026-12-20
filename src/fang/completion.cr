require "cling"
require "./command"

module Fang
  COMPLETION_CMD_NAME            = "completion"
  SHELL_COMP_REQUEST_CMD         = "__complete"
  SHELL_COMP_NO_DESC_REQUEST_CMD = "__completeNoDesc"
  COMPLETION_NO_DESC_FLAG_NAME   = "no-descriptions"
  COMPLETION_NO_DESC_FLAG_DESC   = "disable completion descriptions"

  NUSHELL_COMPLETION_TEMPLATE = <<-'TEXT'
    # nushell completion for __NAME__

    $env.config.completions.external.enable = true
    $env.config.completions.external.completer = (do {
      let previous = $env.config.completions.external.completer
      {|spans|
        if ($spans.0 | path basename) != "__NAME__" {
          if $previous != null { do $previous $spans }
        } else {
          let lines = run-external $spans.0 "__REQ__" ...($spans | skip 1) | complete | get stdout | lines
          if ($lines | is-empty) { null } else {
            let directive = $lines | last | str substring 1.. | into int
            let comps = $lines | drop 1 | where $it != "" and not ($it | str starts-with "_activeHelp_") | each {|line|
              let parts = $line | split row -n 2 "\t"
              {value: $parts.0, description: ($parts | skip 1 | str join)}
            }
            if ($directive bit-and 1) != 0 or (($comps | is-empty) and ($directive bit-and 4) == 0) { null } else { $comps }
          }
        }
      }
    })
    TEXT

  def self.nushell_completion_script(name : String, req : String) : String
    NUSHELL_COMPLETION_TEMPLATE.gsub("__NAME__", name).gsub("__REQ__", req).chomp + "\n"
  end

  def self.completion_long(name : String) : String
    "Generate the autocompletion script for #{name} for the specified shell.\n" \
    "See each sub-command's help for details on how to use the generated script.\n"
  end

  def self.bash_completion_long(name : String) : String
    <<-TEXT
      Generate the autocompletion script for the bash shell.

      This script depends on the 'bash-completion' package.
      If it is not installed already, you can install it via your OS's package manager.

      To load completions in your current shell session:

      \tsource <(#{name} completion bash)

      To load completions for every new session, execute once:

      #### Linux:

      \t#{name} completion bash > /etc/bash_completion.d/#{name}

      #### macOS:

      \t#{name} completion bash > $(brew --prefix)/etc/bash_completion.d/#{name}

      You will need to start a new shell for this setup to take effect.
      TEXT
  end

  def self.zsh_completion_long(name : String) : String
    <<-TEXT
      Generate the autocompletion script for the zsh shell.

      If shell completion is not already enabled in your environment you will need
      to enable it.  You can execute the following once:

      \techo "autoload -U compinit; compinit" >> ~/.zshrc

      To load completions in your current shell session:

      \tsource <(#{name} completion zsh)

      To load completions for every new session, execute once:

      #### Linux:

      \t#{name} completion zsh > "${fpath[1]}/_#{name}"

      #### macOS:

      \t#{name} completion zsh > $(brew --prefix)/share/zsh/site-functions/_#{name}

      You will need to start a new shell for this setup to take effect.
      TEXT
  end

  def self.fish_completion_long(name : String) : String
    <<-TEXT
      Generate the autocompletion script for the fish shell.

      To load completions in your current shell session:

      \t#{name} completion fish | source

      To load completions for every new session, execute once:

      \t#{name} completion fish > ~/.config/fish/completions/#{name}.fish

      You will need to start a new shell for this setup to take effect.
      TEXT
  end

  def self.powershell_completion_long(name : String) : String
    <<-TEXT
      Generate the autocompletion script for powershell.

      To load completions in your current shell session:

      \t#{name} completion powershell | Out-String | Invoke-Expression

      To load completions for every new session, add the output of the above command
      to your powershell profile.
      TEXT
  end

  def self.nushell_completion_long(name : String) : String
    <<-TEXT
      Generate the autocompletion script for nushell.

      To load completions for every new session, execute once:

      \tmkdir ($nu.data-dir | path join "vendor/autoload")
      \t#{name} completion nushell | save -f ($nu.data-dir | path join "vendor/autoload/#{name}.nu")

      You will need to start a new shell for this setup to take effect.
      TEXT
  end

  # Adds fang's nushell completion command to cobra's default completion command.
  def self.add_nushell_completion(root : Cling::Command, args : Array(String)) : Nil
    root.fang_commands.each do |c|
      return if c.fang_name == COMPLETION_CMD_NAME
    end
    init_default_completion_cmd(root, args)
    completion = root.children.values.find { |c| c.fang_name == COMPLETION_CMD_NAME }
    return unless completion

    name = root.fang_name
    no_desc = root.fang_disable_descriptions?
    nushell = Fang::Command.new(
      "nushell",
      use: "nushell",
      short: "Generate the autocompletion script for nushell",
      long: nushell_completion_long(name),
      runnable: true
    )
    nushell.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    if !root.fang_disable_no_desc_flag? && !root.fang_disable_descriptions?
      nushell.add_flag(
        COMPLETION_NO_DESC_FLAG_NAME,
        description: COMPLETION_NO_DESC_FLAG_DESC,
        type: :none
      )
    end
    nushell.fang_run = ->(cmd : Cling::Command, _a : Array(String), options : Cling::Options) do
      req = no_desc ? SHELL_COMP_NO_DESC_REQUEST_CMD : SHELL_COMP_REQUEST_CMD
      if !root.fang_disable_no_desc_flag? && !root.fang_disable_descriptions?
        if options.has?(COMPLETION_NO_DESC_FLAG_NAME)
          value = options.get?(COMPLETION_NO_DESC_FLAG_NAME)
          if value.nil? || value.to_bool? != false
            req = SHELL_COMP_NO_DESC_REQUEST_CMD
          end
        end
      end
      cmd.fang_stdout << nushell_completion_script(name, req)
      nil
    end

    completion.add_command(nushell)
  end

  # Adds cobra's default completion command to c.
  def self.init_default_completion_cmd(root : Cling::Command, args : Array(String)) : Nil
    return if root.fang_disable_default_completion?

    root.fang_commands.each do |cmd|
      if cmd.fang_name == COMPLETION_CMD_NAME || cmd.aliases.includes?(COMPLETION_CMD_NAME)
        return
      end
    end

    have_no_desc_flag = !root.fang_disable_no_desc_flag? && !root.fang_disable_descriptions?
    has_sub_commands = root.children.values.any? do |cmd|
      cmd.fang_name != SHELL_COMP_REQUEST_CMD && cmd.fang_name != "help"
    end

    completion = Fang::Command.new(
      COMPLETION_CMD_NAME,
      use: COMPLETION_CMD_NAME,
      short: "Generate the autocompletion script for the specified shell",
      long: completion_long(root.fang_name),
      hidden: root.fang_hidden_default_completion?,
      runnable: true
    )
    completion.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    root.add_command(completion)

    unless has_sub_commands
      sub_cmd, cmd_args, err = Fang.find_command(root, args)
      if !err.nil? || (sub_cmd.fang_name != COMPLETION_CMD_NAME &&
         (sub_cmd.fang_name != SHELL_COMP_REQUEST_CMD || cmd_args.size <= 1 || cmd_args[0] != COMPLETION_CMD_NAME))
        root.fang_remove_command(completion)
        return
      end
    end

    no_desc = root.fang_disable_descriptions?
    name = root.fang_name

    bash = Fang::Command.new(
      "bash",
      use: "bash",
      short: "Generate the autocompletion script for bash",
      long: bash_completion_long(name),
      runnable: true
    )
    bash.fang_disable_flags_in_use_line = true
    bash.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    if have_no_desc_flag
      bash.add_flag(COMPLETION_NO_DESC_FLAG_NAME, description: COMPLETION_NO_DESC_FLAG_DESC, type: :none)
    end
    bash.fang_run = ->(cmd : Cling::Command, _a : Array(String), options : Cling::Options) do
      include_desc = !completion_no_desc?(no_desc, options)
      cmd.fang_stdout << bash_completion_script(name, include_desc)
      nil
    end

    zsh = Fang::Command.new(
      "zsh",
      use: "zsh",
      short: "Generate the autocompletion script for zsh",
      long: zsh_completion_long(name),
      runnable: true
    )
    zsh.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    if have_no_desc_flag
      zsh.add_flag(COMPLETION_NO_DESC_FLAG_NAME, description: COMPLETION_NO_DESC_FLAG_DESC, type: :none)
    end
    zsh.fang_run = ->(cmd : Cling::Command, _a : Array(String), options : Cling::Options) do
      include_desc = !completion_no_desc?(no_desc, options)
      cmd.fang_stdout << zsh_completion_script(name, include_desc)
      nil
    end

    fish = Fang::Command.new(
      "fish",
      use: "fish",
      short: "Generate the autocompletion script for fish",
      long: fish_completion_long(name),
      runnable: true
    )
    fish.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    if have_no_desc_flag
      fish.add_flag(COMPLETION_NO_DESC_FLAG_NAME, description: COMPLETION_NO_DESC_FLAG_DESC, type: :none)
    end
    fish.fang_run = ->(cmd : Cling::Command, _a : Array(String), options : Cling::Options) do
      include_desc = !completion_no_desc?(no_desc, options)
      cmd.fang_stdout << fish_completion_script(name, include_desc)
      nil
    end

    powershell = Fang::Command.new(
      "powershell",
      use: "powershell",
      short: "Generate the autocompletion script for powershell",
      long: powershell_completion_long(name),
      runnable: true
    )
    powershell.fang_args_validator = ->(cmd : Cling::Command, a : Array(String)) { Fang.no_args(cmd, a) }
    if have_no_desc_flag
      powershell.add_flag(COMPLETION_NO_DESC_FLAG_NAME, description: COMPLETION_NO_DESC_FLAG_DESC, type: :none)
    end
    powershell.fang_run = ->(cmd : Cling::Command, _a : Array(String), options : Cling::Options) do
      include_desc = !completion_no_desc?(no_desc, options)
      cmd.fang_stdout << powershell_completion_script(name, include_desc)
      nil
    end

    completion.add_command(bash)
    completion.add_command(zsh)
    completion.add_command(fish)
    completion.add_command(powershell)
  end

  private def self.completion_no_desc?(no_desc : Bool, options : Cling::Options) : Bool
    return true if no_desc
    if options.has?(COMPLETION_NO_DESC_FLAG_NAME)
      value = options.get?(COMPLETION_NO_DESC_FLAG_NAME)
      return value.nil? || value.to_bool? != false
    end
    false
  end

  # The shell completion scripts are adapted from cobra's generators. They
  # invoke the hidden __complete command and handle the directive protocol.
  def self.completion_request_cmd(include_desc : Bool) : String
    include_desc ? SHELL_COMP_REQUEST_CMD : SHELL_COMP_NO_DESC_REQUEST_CMD
  end

  def self.bash_completion_script(name : String, include_desc : Bool) : String
    comp_cmd = completion_request_cmd(include_desc)
    <<-TEXT
      # bash completion V2 for #{name} -*- shell-script -*-

      __#{name}_get_completion_results() {
          local requestComp lastParam lastChar args
          args=("${words[@]:1}")
          requestComp="${words[0]} #{comp_cmd} ${args[*]}"
          lastParam=${words[$((${#words[@]}-1))]}
          lastChar=${lastParam:$((${#lastParam}-1)):1}
          if [[ -z ${cur} && ${lastChar} != = ]]; then
              requestComp="${requestComp} ''"
          fi
          if [[ ${cur} == -*=* ]]; then
              cur="${cur#*=}"
          fi
          out=$(eval "${requestComp}" 2>/dev/null)
          directive=${out##*:}
          out=${out%:*}
          if [[ ${directive} == "${out}" ]]; then
              directive=0
          fi
          COMPREPLY=()
          while IFS='' read -r comp; do
              [[ -z "$comp" ]] && continue
              comp=${comp%%$'\t'*}
              COMPREPLY+=("$comp")
          done < <(printf "%s\n" "${out}")
      }

      __start_#{name}() {
          local cur prev words cword
          if declare -F _init_completion >/dev/null 2>&1; then
              _init_completion -n =: || return
          else
              COMPREPLY=()
              cword=$COMP_CWORD
              words=("${COMP_WORDS[@]}")
              cur="${COMP_WORDS[COMP_CWORD]}"
          fi
          __#{name}_get_completion_results
      }

      complete -o default -F __start_#{name} #{name}
      TEXT
  end

  def self.zsh_completion_script(name : String, include_desc : Bool) : String
    comp_cmd = completion_request_cmd(include_desc)
    <<-TEXT
      #compdef #{name}

      __#{name}_debug() {
          if [[ -n "${BASH_COMP_DEBUG_FILE:-}" ]]; then
              echo "$*" >> "${BASH_COMP_DEBUG_FILE}"
          fi
      }

      _#{name}() {
          local requestComp out directive
          requestComp="${words[1]} #{comp_cmd} ${words[2,-1]}"
          out=$(eval "${requestComp}" 2>/dev/null)
          directive=${out##*:}
          out=${out%:*}
          local -a completions
          completions=("${(@f)out}")
          _describe '#{name}' completions
      }

      compdef _#{name} #{name}
      TEXT
  end

  def self.fish_completion_script(name : String, include_desc : Bool) : String
    comp_cmd = completion_request_cmd(include_desc)
    var = name.gsub('-', "_").gsub(':', "_")
    <<-TEXT
      # fish completion for #{name} -*- shell-script -*-

      function __#{var}_perform_completion
          set -l args (commandline -opc)
          set -l lastArg (string escape -- (commandline -ct))
          set -l requestComp "$args[1] #{comp_cmd} $args[2..-1] $lastArg"
          eval $requestComp 2>/dev/null
      end

      complete -c #{name} -f -a '(__#{var}_perform_completion)'
      TEXT
  end

  def self.powershell_completion_script(name : String, include_desc : Bool) : String
    comp_cmd = completion_request_cmd(include_desc)
    var = name.gsub('-', "_").gsub(':', "_")
    <<-TEXT
      # powershell completion for #{name} -*- shell-script -*-

      Register-ArgumentCompleter -CommandName '#{name}' -ScriptBlock {
          param($WordToComplete, $CommandAst, $CursorPosition)
          $command = $CommandAst.ToString()
          $out = & $command.Split(' ')[0] #{comp_cmd} $command 2>$null
          $out | Select-Object -SkipLast 1 | ForEach-Object {
              $parts = $_ -split "`t", 2
              [System.Management.Automation.CompletionResult]::new($parts[0], $parts[0], 'ParameterValue', $parts[0])
          }
      }
      TEXT
  end
end
