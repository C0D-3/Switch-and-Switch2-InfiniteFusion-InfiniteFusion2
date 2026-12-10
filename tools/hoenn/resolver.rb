# All pack paths are relative to the mounted game. Keep saved IDs unchanged.
module HoennSprites
  ROOT = "Graphics/IFPack"
  INDEX = "Data/IFPack"
  @roles = {}
  @imports = {}

  def self.path(head, body = nil, alt = "")
    kind = body ? "Fusion" : "Base"
    stem = body ? "#{head}.#{body}" : head.to_s
    parent = body ? "#{head}/#{Integer(body) / 64}" : head.to_s
    "#{ROOT}/#{kind}/#{parent}/#{stem}#{alt}.png"
  end

  def self.import_dir(head, body)
    return "#{ROOT}/Imports/Base/#{head}" unless body
    "#{ROOT}/Imports/Fusion/#{head}/#{Integer(body) / 64}"
  end

  def self.existing(path)
    path if path && File.file?(path)
  end

  def self.find(head, body = nil, alt = "")
    return unless head.to_s.match?(/\A\d+\z/) && (!body || body.to_s.match?(/\A\d+\z/))
    return unless alt.to_s.match?(/\A[a-z]*\z/i)
    target = path(head, body, alt)
    name = File.basename(target)
    # New imports are separate from the immutable pack.
    dir = import_dir(head, body)
    return "#{dir}/#{name}" if File.file?("#{dir}/#{name}")
    return target if File.file?(target)
    legacy = body ? "#{Settings::CUSTOM_BATTLERS_FOLDER_INDEXED}#{head}" : Settings::CUSTOM_BASE_SPRITES_FOLDER.chomp("/")
    existing("#{legacy}/#{name}") || (!body && existing("#{ROOT}/LegacyBase/#{head}/#{name}")) || nil
  end

  def self.entries(dir)
    return @imports[dir] if @imports.key?(dir)
    @imports.shift if @imports.length >= 32
    @imports[dir] = File.directory?(dir) ? Dir.children(dir) : []
  end

  def self.imported(head, body = nil)
    prefix = body ? "#{head}.#{body}" : head.to_s
    legacy = body ? "#{Settings::CUSTOM_BATTLERS_FOLDER_INDEXED}#{head}" : Settings::CUSTOM_BASE_SPRITES_FOLDER.chomp("/")
    [import_dir(head, body), legacy].flat_map do |dir|
      entries(dir).grep(/\A#{Regexp.escape(prefix)}[a-z]*\.png\z/i).map { |n| "local_#{dir}/#{n}" }
    end
  end

  def self.prepare_import(name)
    match = /\A(\d+)(?:\.(\d+))?[a-z]*\.png\z/i.match(name)
    return unless match
    dir = import_dir(match[1], match[2])
    mkdirs(dir)
    @imports.delete(dir)
    dir
  end

  def self.mkdirs(dir)
    return dir if File.directory?(dir)
    current = ""
    dir.split("/").each do |part|
      current = current.empty? ? part : "#{current}/#{part}"
      Dir.mkdir(current) unless File.directory?(current)
    end
    dir
  end

  # At most 128 IDs per icon bucket, including normal and shiny forms.
  def self.icon_prefix(dex)
    bucket = Integer(dex) / 128
    dir = mkdirs("#{ROOT}/Cache/Icons/#{bucket / 128}/#{bucket}")
    sprintf("%s/icon%03d", dir, dex)
  end

  # Role data is grouped by head and read only when needed.
  def self.roles(stem)
    head = stem.split(".", 2).first
    return {} unless head && head.match?(/\A\d+\z/)
    unless @roles.key?(head)
      @roles.shift if @roles.size >= 8
      group = {}
      file = "#{INDEX}/roles/#{head}.txt"
      if File.file?(file)
        File.foreach(file) do |line|
          name, role = line.chomp.split(":", 2)
          key = name.sub(/[a-z]+\z/, "")
          (group[key] ||= {})[name[key.length..-1]] = role
        end
      end
      @roles[head] = group
    end
    @roles[head][stem] || {}
  end

  def self.triple_paths(original)
    stem = File.basename(original, ".png")
    return [] unless stem.match?(/\A\d+\.\d+\.\d+\z/)
    ["#{ROOT}/Other/Triples", "#{ROOT}/Fusion/#{stem.split('.').first}"].flat_map do |dir|
      entries(dir).grep(/\A#{Regexp.escape(stem)}[a-z]*\.png\z/).sort.map { |n| "#{dir}/#{n}" }
    end
  end

  def self.triple(original, alt = "")
    return original if pbResolveBitmap(original) && alt.to_s.start_with?("local_")
    return original if original.start_with?(ROOT + "/") && existing(original)
    stem = File.basename(original, ".png")
    target = existing("#{ROOT}/Other/Triples/#{stem}#{alt}.png")
    target || original
  end

  def self.egg(id)
    existing("#{ROOT}/Other/Eggs/#{id}.png")
  end

  def self.log(path, sprite, error)
    message = "#{sprite.type} head=#{sprite.head_id} body=#{sprite.body_id} alt=#{sprite.alt_letter} path=#{path}: #{error.class}: #{error.message}"
    File.open("hoenn-sprite-errors.log", "a") { |file| file.puts(message) }
  rescue SystemCallError
    echoln(message)
  end

  def self.resolve(sprite)
    saved = sprite.local_path
    if sprite.type == :TRIPLE
      original = saved || BattleSpriteLoader.new.getSpecialSpriteName(sprite.head_id)
      return triple(original, sprite.alt_letter)
    end
    return saved if saved && pbResolveBitmap(saved)
    return nil if sprite.type == :AUTOGEN && sprite.alt_letter == "autogen"
    head, body = sprite.head_id, sprite.body_id
    alt = sprite.alt_letter.to_s
    alt = File.basename(alt, ".png")[/[a-z]+\z/i].to_s if alt.start_with?("local_")
    exact = find(head, body, alt)
    return exact if exact
    return nil if sprite.type == :AUTOGEN
    main = find(head, body) unless alt.empty?
    return main if main
    stem = body ? "#{head}.#{body}" : head.to_s
    other = roles(stem).find { |letter, role| letter != alt && role == "main" }&.first
    find(head, body, other) if other && other != alt && other != ""
  end
end

