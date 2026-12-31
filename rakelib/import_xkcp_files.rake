require 'fileutils'
require 'json'
require 'pathname'
require 'rake/tasklib'
require 'singleton'

autoload :Nokogiri, 'nokogiri'

# Provides the 'import_xkcp_files' task
#
class ImportXKCPFilesTask < Rake::TaskLib
  include Singleton

  ROOT = Pathname(__dir__).parent
  EXT_DIR = ROOT.join('ext/digest/kangarootwelve').freeze
  IMPL_FILES = %w[ext.c utils.h].freeze
  PERSISTENT_TARGETS = %w[KangarooTwelve].freeze
  TARGETS_DIR = EXT_DIR.join('targets').freeze
  TARGETS_LIST_FILE = EXT_DIR.join('targets/list').freeze
  TARGET_EXCLUSION_PATTERN = /^(Xoo|Ket)/.freeze
  XKCP_COPY_DIR = EXT_DIR.join('XKCP').freeze
  XKCP_DIR = ROOT.join('XKCP').freeze

  def initialize
    super
    define
  end

  def define
    desc 'Import needed XKCP files and prepare target directories'
    task import_xkcp_files: ['XKCP/Makefile.build', :clean] do
      execute_task
    end
  end

private
  def xml_node_to_hash(node)
    result = node.attribute_nodes.each_with_object({}) do |attr, hash|
      hash["@#{attr.name}"] = attr.value
    end

    node.element_children.each do |child|
      child_value = xml_node_to_hash(child)

      result[child.name] =
        if result.key?(child.name)
          existing = result[child.name]
          existing.is_a?(Array) ? existing << child_value : [existing, child_value]
        else
          child_value
        end
    end

    text = node.children.select(&:text?).map(&:text).join.strip

    if result.empty?
      text.empty? ? nil : text
    else
      result['#text'] = text unless text.empty?
      result
    end
  end

  def extension_and_compiler_match?(ext, compiler)
    (ext == 'c' && %w[gcc msvc].include?(compiler)) ||
      (%w[s S].include?(ext) && %w[gcc gas].include?(compiler))
  end

  def create_delegate_files(target_dir, needed_files)
    delegate_file_reg = {}

    [
      needed_files.map{ |file_data| XKCP_COPY_DIR + file_data['@file'] },
      IMPL_FILES.map{ |file| EXT_DIR + file }
    ].flatten.each do |file|
      delegate_file = target_dir + file.basename.to_s.gsub(/\.s$/, '.S')
      raise "Delegate file conflict: #{delegate_file}" if delegate_file_reg.key? delegate_file
      delegate_file_reg[delegate_file] = true
      puts "Creating #{delegate_file}."
      delegate_file.binwrite("#include \"#{file.relative_path_from(target_dir)}\"\n")
    end
  end

  def get_targets(build_data)
    build_data['group']
      .find{ |e| e.is_a?(Hash) && e['@all'] == 'XKCP' }['product']['factor']
      .find{ |e| e['@set'] =~ /reference/ }['@set'].split
      .reject{ |t| t =~ /reference/ }
  end

  def get_target_dir(target_name)
    TARGETS_DIR + target_name.downcase
  end

  def get_fragments(build_data)
    build_data['group']
      .select{ |e| e['@base'] =~ %r{^lib/} }
      .flat_map{ |e| e['fragment'] }
      .concat(build_data['fragment'])
      .reject(&:nil?)
  end

  def map_fragments(fragments)
    fragments.each_with_object({}) do |fragment, hash|
      name = fragment['@name'] or raise 'Fragment with no name encountered.'
      raise "Duplicate fragment with name '#{name}' found." if hash.key? name
      hash[name] = fragment
    end
  end

  def get_needed_fragments_internal(target_names, mapped_fragments, hash, reverse_dep)
    target_names.each do |name|
      if TARGET_EXCLUSION_PATTERN =~ name
        warn "Target matches exclusion pattern: #{name}; needed by: #{reverse_dep || '*'}"
        next
      end

      unless hash.key?(name)
        fragment = mapped_fragments[name] or raise "Fragment of '#{name}' not found."
        next_target_names = (fragment['@inherits'] || '').split
        get_needed_fragments_internal(next_target_names, mapped_fragments, hash, name)
        hash[name] = fragment
      end
    end

    hash
  end

  def get_needed_fragments(target_names, mapped_fragments)
    get_needed_fragments_internal(target_names, mapped_fragments, {}, nil).values
  end

  def get_fragment_files(fragments, include_flags: false)
    hash = {}

    fragments.each do |fragment|
      fragment.values_at('c', 'h', 'inc', 's', 'S').compact.flatten.map(&:dup).each do |entry|
        file = entry.is_a?(Hash) ? entry.delete('#text') : entry
        raise "Not a file path: #{file.inspect}" unless file.is_a? String

        if include_flags
          file_data = { '@file' => file }
          file_data.merge!(entry) if entry.is_a?(Hash)

          if (existing_file_data = hash[file])
            unless existing_file_data == file_data
              raise "Repeating file data entry differ from existing: #{file_data.inspect}"
            end
          else
            hash[file] = file_data
          end
        else
          hash[file] = file
        end
      end
    end

    hash.values
  end

  def create_new_directories(*dirs)
    dirs.each do |dir|
      FileUtils.rm_rf dir
      FileUtils.mkdir dir
    end
  end

  def copy_files(files, src_dir, dest_dir)
    files.each do |file|
      src = src_dir + file
      dest = dest_dir + file
      puts "Copying '#{src}' to '#{dest}'."
      FileUtils.mkdir_p dest.dirname
      FileUtils.install src, dest
    end
  end

  def get_target_config(fragments)
    fragments.map do |fragment|
      config = fragment['config'] || []
      config.is_a?(Array) ? config : config.split
    end.flatten.uniq
  end

  def get_target_defines(fragments)
    fragments.map do |fragment|
      define = fragment['define'] || []
      define.is_a?(Array) ? define : define.split
    end.flatten.uniq
  end

  def create_defines_file(defines, target_dir)
    unless defines.empty?
      defines_file = target_dir + 'defs'
      puts "Creating #{defines_file}."
      defines_file.open('w'){ |io| io.puts defines }
    end
  end

  def get_file_flags(files)
    files.each_with_object({}) do |file_data, hash|
      file = file_data['@file']
      flags = file_data
                .select{ |k, _| %w[@gcc @gas @msvc].include?(k) }
                .map{ |k, v| [k.sub(/^@/, ''), v] }
                .to_h
      hash[file] = flags unless flags.empty?
    end
  end

  def translate_file_flag_paths(flags)
    flags.map{ |file, flags| [File.basename(file), flags] }.to_h
  end

  def create_file_flags_file(flags, target_dir)
    unless flags.empty?
      flags_file = target_dir + 'file_flags.json'
      puts "Creating #{flags_file}."
      File.write(flags_file, translate_file_flag_paths(flags).to_json)
    end
  end

  def get_target_flags(fragments)
    fragments.each_with_object({}) do |fragment, hash|
      %w[gcc gas msvc].each do |compiler|
        (hash[compiler] ||= []).push(fragment[compiler]).flatten! if fragment.key?(compiler)
      end
    end
  end

  def create_target_flags_file(flags, target_dir)
    unless flags.empty?
      flags_file = target_dir + 'flags.json'
      puts "Creating #{flags_file}."
      File.write(flags_file, flags.to_json)
    end
  end

  def create_target_dir(target_name, needed_fragments)
    needed_files = get_fragment_files(needed_fragments, include_flags: true)
    defines = get_target_defines(needed_fragments)
    file_flags = get_file_flags(needed_files)
    target_flags = get_target_flags(needed_fragments)
    target_dir = get_target_dir(target_name)
    FileUtils.mkdir target_dir
    create_delegate_files(target_dir, needed_files)
    create_defines_file(defines, target_dir)
    create_file_flags_file(file_flags, target_dir)
    create_target_flags_file(target_flags, target_dir)
  end

  def create_target_dirs_and_get_all_config(targets, mapped_fragments)
    targets.each_with_object({}) do |target_name, all_config|
      needed_fragments = get_needed_fragments([target_name] + PERSISTENT_TARGETS, mapped_fragments)
      create_target_dir(target_name, needed_fragments)
      all_config[target_name] = get_target_config(needed_fragments)
    end
  end

  def get_common_config(all_config)
    all_config.values.flatten
      .each_with_object(Hash.new(0)){ |v, h| h[v] += 1 }
      .select{ |_, v| v == all_config.length }.keys
  end

  def create_common_config_file(common_config)
    unless common_config.empty?
      config_h_file = TARGETS_DIR + 'config.h'
      puts "Creating #{config_h_file}."

      config_h_file.open('w') do |io|
        io.puts(common_config.map{ |e| "#define #{e}" })
      end
    end
  end

  def create_target_config_files(targets, all_config, common_config)
    targets.each do |target_name|
      config = all_config[target_name].reject{ |e| common_config.include? e }

      unless common_config.empty? && config.empty?
        config_h_file = get_target_dir(target_name) + 'config.h'
        puts "Creating #{config_h_file}."

        config_h_file.open('w') do |io|
          io.puts '#include "../config.h"' unless common_config.empty?
          io.puts(config.map{ |e| "#define #{e}" }) unless config.empty?
        end
      end
    end
  end

  def create_targets_list_file(targets)
    TARGETS_LIST_FILE.open('w'){ |io| io.puts targets.map(&:downcase) }
  end

public
  def execute_task
    doc = Dir.chdir(XKCP_DIR){ Nokogiri::XML(File.read('Makefile.build'), &:xinclude) }
    build_data = xml_node_to_hash(doc.root)
    targets = get_targets(build_data)
    fragments = get_fragments(build_data)
    mapped_fragments = map_fragments(fragments)
    all_needed_fragments = get_needed_fragments(targets + PERSISTENT_TARGETS, mapped_fragments)
    all_needed_files = get_fragment_files(all_needed_fragments)
    create_new_directories(TARGETS_DIR, XKCP_COPY_DIR)
    copy_files(all_needed_files, XKCP_DIR, XKCP_COPY_DIR)
    all_config = create_target_dirs_and_get_all_config(targets, mapped_fragments)
    common_config = get_common_config(all_config)
    create_common_config_file(common_config)
    create_target_config_files(targets, all_config, common_config)
    create_targets_list_file(targets)
  end
end

ImportXKCPFilesTask.instance
