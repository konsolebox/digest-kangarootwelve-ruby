require 'json'
require 'mkmf'
require 'pathname'
require 'singleton'

unless respond_to? :append_cflags
  def append_cflags(flags)
    old_cflags = $CFLAGS.dup
    $CFLAGS << ' ' << flags
    $CFLAGS = old_cflags unless try_compile('int main(void) { return 0; }')
  end
end

class CreateMakefile
  include Singleton

  def run
    validate_target
    apply_defs
    apply_srcs
    enable_warnings
    apply_target_cflags
    have_header('ruby/digest.h')
    have_func('rb_digest_make_metadata', 'ruby/digest.h')
    create_makefile('digest/kangarootwelve', target_dir.to_s)
    add_suffix_rule_for_s
    add_custom_file_targets
    File.write('Makefile', "\nV = 1", mode: 'a') if enable_config('verbose-mode')
    File.write('Makefile', "\next.o: $(srcdir)/../../ext.c", mode: 'a')
  end

private
  def ext
    @ext ||= Pathname(__dir__)
  end

  def targets
    @targets ||= begin
      targets_list_file = ext / 'targets' / 'list'
      targets_list_file.readlines.map(&:chomp)
    end
  end

  def target
    @target ||= (with_config('target') || 'compact').downcase
  end

  def target_dir
    @target_dir ||= ext / 'targets' / target
  end

  def target_flags
    @target_flags ||= begin
      flags_file = target_dir / 'flags.json'
      (flags_file.exist? && JSON.parse(flags_file.read)) || {}
    end
  end

  def target_source_files
    @target_source_files ||= Dir.glob(target_dir.join('*.{c,s,S}').to_s)
  end

  def compiler_family
    @compiler_family ||=
      if have_macro('_MSC_VER')
        :msvc
      elsif have_macro('__clang__')
        :clang
      elsif have_macro('__GNUC__')
        :gcc
      else
        warn 'Unknown compiler family; treating as gcc.'
        :gcc
      end
  end

  def validate_target
    raise "Invalid target: #{target}" unless targets.include? target

    if target_source_files.any?{ |file| file.end_with?('.S') } &&
       (compiler_family == :msvc || RbConfig::CONFIG['target_os'] =~ /mingw|mswin/)
      raise "Target '#{target}' is incompatible with OS/compiler."
    end
  end

  def apply_defs
    target_defs_file = target_dir / 'defs'
    $defs.concat(target_defs_file.readlines.map{ |e| "-D#{e.chomp}" }) if target_defs_file.exist?
  end

  def apply_srcs
    $srcs = target_source_files
  end

  def enable_warnings
    if enable_config('all-warnings')
      if compiler_family == :msvc
        append_cflags '/W4'
      else
        append_cflags '-Wall'
      end
    end
  end

  def flatjoin(*values, sep: ' ')
    values.flatten.compact.join(sep)
  end

  def compose_cflags(flags)
    if compiler_family == :msvc
      flatjoin(flags['msvc'])
    else
      gas_flags = flags['gas'] && !flags['gas'].empty? ?
                  flatjoin('-Wa', flags['gas'], sep: ',').gsub(/\s+/, ',') : nil
      flatjoin(flags['gcc'], gas_flags)
    end
  end

  def target_cflags
    @target_cflags ||= compose_cflags(target_flags)
  end

  def apply_target_cflags
    append_cflags(target_cflags) unless target_cflags.empty?
  end

  def add_suffix_rule_for_s
    return if compiler_family == :msvc

    File.open('Makefile', 'a') do |io|
      io.puts
      io.puts <<EOF
.S.o:
\t$(ECHO) compiling $(<)
\t$(Q) #{MakeMakefile::COMPILE_C}
EOF
    end
  end

  def compose_custom_compile_command(file, extra_flags)
    MakeMakefile::COMPILE_C.dup.tap do |command|
      command.sub!('$(CFLAGS)', "$(CFLAGS) #{extra_flags}") unless extra_flags.empty?
      command.sub!('$<', "$(srcdir)/#{file}")
      command.strip!
    end
  end

  def add_custom_file_target(file, flags)
    extra_flags = compose_cflags(flags)

    File.open('Makefile', 'a') do |io|
      io.puts
      io.puts <<EOF
#{file.sub(/\.[cS]$/, '')}.#{$OBJEXT}: $(srcdir)/#{file}
\t$(ECHO) compiling $(srcdir)/#{file}
\t$(Q) #{compose_custom_compile_command(file, extra_flags)}
EOF
    end
  end

  def add_custom_file_targets
    file_flags_file = target_dir / 'file_flags.json'

    if file_flags_file.exist?
      JSON.parse(file_flags_file.read).each do |file, flags|
        add_custom_file_target(file, flags)
      end
    end
  end
end

CreateMakefile.instance.run
