# All pack paths are relative to the mounted game. Keep saved IDs unchanged.
module SwitchSprites
  ROOT = "Graphics/IFPack"
  INDEX = SharedHoennPack::INDEX
  @roles = {}
  @imports = {}

  def self.path(head, body = nil, alt = "")
    kind = body ? "Fusion" : "Base"
    stem = body ? "#{head}.#{body}" : head.to_s
    "#{ROOT}/#{kind}/#{head}/#{stem}#{alt}.png"
  end

  def self.import_dir(head, body)
    "#{ROOT}/Imports/#{body ? 'Fusion' : 'Base'}/#{head}"
  end

  def self.existing(path)
    path if path && SharedHoennPack.file?(path)
  end

  def self.find(head, body = nil, alt = "")
    return unless head.to_s.match?(/\A\d+\z/) && (!body || body.to_s.match?(/\A\d+\z/))
    return unless alt.to_s.match?(/\A[a-z]*\z/i)
    target = path(head, body, alt)
    name = File.basename(target)
    # New imports are separate from the immutable pack.
    dir = import_dir(head, body)
    return "#{dir}/#{name}" if entries(dir).include?(name)
    return target if SharedHoennPack.file?(target)
    legacy = body ? "#{Settings::CUSTOM_BATTLERS_FOLDER_INDEXED}#{head}" : Settings::CUSTOM_BASE_SPRITES_FOLDER.chomp("/")
    existing("#{legacy}/#{name}") || (!body && existing("#{ROOT}/LegacyBase/#{head}/#{name}")) || nil
  end

  def self.entries(dir)
    return @imports[dir] if @imports.key?(dir)
    @imports.shift if @imports.length >= 32
    physical = SharedHoennPack.physical(dir)
    @imports[dir] = File.directory?(physical) ? Dir.children(physical) : []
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
    return original if original.start_with?(ROOT + "/") && existing(original)
    stem = File.basename(original, ".png")
    target = existing("#{ROOT}/Other/Triples/#{stem}#{alt}.png")
    target || original
  end

  def self.egg(id)
    existing("#{ROOT}/Other/Eggs/#{id}.png")
  end

  def self.resolve(sprite)
    saved = sprite.local_path
    if sprite.type == :TRIPLE
      original = saved || BattleSpriteLoader.new.getSpecialSpriteName(sprite.head_id)
      return triple(original, sprite.alt_letter)
    end
    return saved if existing(saved)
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
    other = roles(stem).keys.first
    find(head, body, other) if other && other != alt && other != ""
  end
end

class BattleSpriteLoader
  def initialize
    @download_allowed = true
  end

  def load_pif_sprite_directly(pif_sprite)
    path = SwitchSprites.resolve(pif_sprite)
    return AnimatedBitmap.new(path) if path
    type = pif_sprite.body_id ? pif_sprite.type : :BASE
    extractor = get_sprite_extractor_instance(type)
    extractor.load_sprite(pif_sprite, false) || handle_unloaded_sprites(extractor, pif_sprite)
  end

  #random alt
  def load_random_alt_for_pif_sprite(pif_sprite)
    case pif_sprite.type
    when :CUSTOM, :AUTOGEN
      load_fusion_sprite(pif_sprite.head_id, pif_sprite.body_id)
    when :BASE
      load_base_sprite(pif_sprite.head_id)
    end
  end

  # Only preloads if the pokemon's sprite has been assigned an alt letter
  def preload_sprite_from_pokemon(pokemon)
    return if !pokemon
    substitution_id = get_sprite_substitution_id_from_dex_number(pokemon.species)
    # echoln substitution_id
    # echoln $PokemonSystem.alt_sprite_substitutions
    pif_sprite = $PokemonSystem.alt_sprite_substitutions[substitution_id] if $PokemonGlobal
    if !pif_sprite
      pif_sprite = get_pif_sprite_from_species(pokemon.species)
    end
    preload(pif_sprite)
  end

  #loads a sprite into cache without actually returning it
  # Does not download spritesheet
  def preload(pif_sprite)
    echoln "preloading"
    previous_download_allowed = @download_allowed
    @download_allowed = false
    load_random_alt_for_pif_sprite(pif_sprite)
    @download_allowed = previous_download_allowed
  end

  def clear_sprites_cache(type)
    extractor = get_sprite_extractor_instance(type)
    extractor.clear_cache
  end

  def load_from_dex_number(dex_number)
    if dex_number > NB_POKEMON
      if dex_number > ZAPMOLCUNO_NB #Triple Fusion
        return load_triple_fusion_sprite(dex_number)
      else
        #Regular fusion
        body_id = getBodyID(dex_number)
        head_id = getHeadID(dex_number, body_id)
        return load_fusion_sprite(head_id, body_id)
      end
    else
      #base pokemon
      return load_base_sprite(dex_number)
    end
  end

  def registerSpriteSubstitution(pif_sprite)
    substitution_id = get_sprite_substitution_id_from_dex_number(pif_sprite.species)
    $PokemonSystem.alt_sprite_substitutions[substitution_id] = pif_sprite
  end

  def obtain_pif_sprite(species)
    species_data = GameData::Species.get(species)
    if species_data.is_triple_fusion
      pif_sprite = select_new_pif_triple_sprite(species_data.id_number)
    elsif species_data.is_fusion
      head= species_data.get_head_species
      body = species_data.get_body_species
      pif_sprite = select_new_pif_fusion_sprite(head, body)
    else
      pif_sprite = select_new_pif_base_sprite(species_data.id_number)
    end
    return pif_sprite
  end
  def obtain_fusion_pif_sprite(head_id,body_id)
    substitution_id = get_sprite_substitution_id_for_fusion(head_id, body_id)
    pif_sprite = $PokemonSystem.alt_sprite_substitutions[substitution_id] if $PokemonGlobal

    if !pif_sprite || $PokemonSystem.random_sprites
      pif_sprite = select_new_pif_fusion_sprite(head_id, body_id)
      local_path = check_for_local_sprite(pif_sprite)
      if local_path
        pif_sprite.local_path = local_path
        pif_sprite.type = :CUSTOM
      end
      substitution_id = get_sprite_substitution_id_for_fusion(head_id, body_id)
      $PokemonSystem.alt_sprite_substitutions[substitution_id] = pif_sprite if $PokemonGlobal && !$PokemonSystem.random_sprites
    end
    return pif_sprite
  end


  def load_fusion_sprite(head_id, body_id)
    pif_sprite = obtain_fusion_pif_sprite(head_id,body_id)
    load_pif_sprite_directly(pif_sprite)
  end

  def load_base_sprite(dex_number)
    substitution_id = get_sprite_substitution_id_from_dex_number(dex_number)
    pif_sprite = $PokemonSystem.alt_sprite_substitutions[substitution_id] if $PokemonGlobal
    if !pif_sprite || $PokemonSystem.random_sprites
      pif_sprite = select_new_pif_base_sprite(dex_number)
      local_path = check_for_local_sprite(pif_sprite)
      if local_path
        pif_sprite.local_path = local_path
      end

      $PokemonSystem.alt_sprite_substitutions[substitution_id] = pif_sprite if $PokemonGlobal && !$PokemonSystem.random_sprites
    end
    load_pif_sprite_directly(pif_sprite)
  end

  def load_pif_sprite_pokemon(pokemon)
    pif_sprite = pokemon.pif_sprite
    unless pokemon.pif_sprite
      pif_sprite = GameData::Species.front_pif_sprite(pokemon.species, pokemon.shiny?, pokemon.body_shiny, pokemon.head_shiny)
      pokemon.pif_sprite = pif_sprite
    end
    return load_pif_sprite_directly(pif_sprite)
  end

  def handle_unloaded_sprites(extractor,pif_sprite)
    if extractor.is_a?(CustomSpriteExtracter)
      auto = PIFSprite.new(:AUTOGEN, pif_sprite.head_id, pif_sprite.body_id, "autogen")
      bitmap = AutogenExtracter.instance.load_sprite(auto, false)
      return bitmap if bitmap
    end
    $Trainer.seen_qmarks_sprite = true if $Trainer
    AnimatedBitmap.new(Settings::DEFAULT_SPRITE_PATH)
  end

    #Always loaded from local individual sprites
  def load_triple_fusion_sprite(dex_number)
    sprite_path = getSpecialSpriteName(dex_number)
    selected = $PokemonSystem&.alt_sprite_substitutions&.[](dex_number)
    if selected && selected.type == :TRIPLE
      return AnimatedBitmap.new(SwitchSprites.resolve(selected))
    end
    return AnimatedBitmap.new(SwitchSprites.triple(sprite_path))
  end

  def get_sprite_extractor_instance(type)
    case type
    when :AUTOGEN
      return AutogenExtracter.instance
    when :CUSTOM
      return CustomSpriteExtracter.instance
    when :BASE
      return BaseSpriteExtracter.instance
    else
      raise ArgumentError, "Unknown sprite type: #{type}"
    end
  end

  def check_for_local_sprite(pif_sprite)
    SwitchSprites.resolve(pif_sprite)
  end

  def get_pif_sprite_from_species(species)
    substitution_id = get_sprite_substitution_id_from_dex_number(species)
    pif_sprite = $PokemonSystem.alt_sprite_substitutions[substitution_id] if $PokemonGlobal
    return pif_sprite if pif_sprite
    species_data = GameData::Species.get(species)
    if species_data.id_number <= NB_POKEMON #base pokemon
      return select_new_pif_base_sprite(species_data.id_number)
    else #isFusion
      return select_new_pif_fusion_sprite(species_data.get_head_species, species_data.get_body_species)
    end
  end


  def select_new_pif_triple_sprite(dex_number)
    sprite= PIFSprite.new(:TRIPLE, dex_number, nil, "")
    sprite.local_path = getSpecialSpriteName(dex_number)
    echoln sprite.local_path
    return sprite
  end


  #
  # Flow:
  # #   if none found in cache, look for custom sprite in custom spritesheet (download if can't find spritesheet or new spritepack released)
  #   if  none found, load from autogen spritesheet

  def select_new_pif_fusion_sprite(head_id, body_id)
    species_symbol = "B#{body_id}H#{head_id}".to_sym
    spritename = get_fusion_spritename(head_id,body_id)
    customSpritesList = $game_temp.custom_sprites_list[species_symbol]
    alt_letter = ""
    if customSpritesList
      alt_letter = get_random_alt_letter_for_custom(head_id,body_id,true)
      type = :CUSTOM
      type = :AUTOGEN if !alt_letter
    else
      type = :AUTOGEN
    end
    if $PokemonTemp.forced_alt_sprites && $PokemonTemp.forced_alt_sprites.include?(spritename)
      alt_letter = $PokemonTemp.forced_alt_sprites[spritename]
    end
    if $game_switches && $game_switches[SWITCH_RANDOM_REFERENCE_SPRITES]
      unless $PokemonTemp.selected_reference_sprites
        $PokemonTemp.selected_reference_sprites = getSelectedReferenceSprites()
      end
      unless $PokemonTemp.reference_sprite_index
        $PokemonTemp.reference_sprite_index = build_reference_sprite_index($PokemonTemp.selected_reference_sprites)
      end

      matching_alts = $PokemonTemp.reference_sprite_index[spritename]
      if matching_alts && !matching_alts.empty?
        alt_letter = matching_alts.sample
        type = :CUSTOM
      end
    end


    return PIFSprite.new(type, head_id, body_id, alt_letter)
  end

  def build_reference_sprite_index(list)
    index = Hash.new { |h, k| h[k] = [] }
    list.each do |entry|
      # spritename portion is digits/dots only; alt suffix is trailing lowercase letters
      if entry =~ /\A([\d.]+)([a-z]*)\z/
        index[$1] << $2
      end
    end
    index
  end

  def select_new_pif_base_sprite(dex_number)
    random_alt = get_random_alt_letter_for_unfused(dex_number, true) #nil if no main
    random_alt = "" if !random_alt
    pif_sprite = PIFSprite.new(:BASE, dex_number, nil, random_alt)
    local_path = check_for_local_sprite(pif_sprite)
    if local_path
      pif_sprite.local_path = local_path
    end
    return pif_sprite
  end

  #todo refactor by using get_triple_fusion_components()
  def getSpecialSpriteName(dexNum)
    base_path = "Graphics/Battlers/special/"
    echoln dexNum
    echoln Settings::ZAPMOLCUNO_NB + 31
    case dexNum
    when Settings::ZAPMOLCUNO_NB
      return sprintf(base_path + "144.145.146")
    when Settings::ZAPMOLCUNO_NB + 1
      return sprintf(base_path + "144.145.146")
    when Settings::ZAPMOLCUNO_NB + 2
      return sprintf(base_path + "243.244.245")
    when Settings::ZAPMOLCUNO_NB + 3
      return sprintf(base_path +"340.341.342")
    when Settings::ZAPMOLCUNO_NB + 4
      return sprintf(base_path +"343.344.345")
    when Settings::ZAPMOLCUNO_NB + 5
      return sprintf(base_path +"349.350.351")
    when Settings::ZAPMOLCUNO_NB + 6
      return sprintf(base_path +"151.251.381")
    when Settings::ZAPMOLCUNO_NB + 11
      return sprintf(base_path +"150.348.380")
      #starters
    when Settings::ZAPMOLCUNO_NB + 7
      return sprintf(base_path +"3.6.9")
    when Settings::ZAPMOLCUNO_NB + 8
      return sprintf(base_path +"154.157.160")
    when Settings::ZAPMOLCUNO_NB + 9
      return sprintf(base_path +"278.281.284")
    when Settings::ZAPMOLCUNO_NB + 10
      return sprintf(base_path +"318.321.324")
      #starters prevos
    when Settings::ZAPMOLCUNO_NB + 12
      return sprintf(base_path +"1.4.7")
    when Settings::ZAPMOLCUNO_NB + 13
      return sprintf(base_path +"2.5.8")
    when Settings::ZAPMOLCUNO_NB + 14
      return sprintf(base_path +"152.155.158")
    when Settings::ZAPMOLCUNO_NB + 15
      return sprintf(base_path +"153.156.159")
    when Settings::ZAPMOLCUNO_NB + 16
      return sprintf(base_path +"276.279.282")
    when Settings::ZAPMOLCUNO_NB + 17
      return sprintf(base_path +"277.280.283")
    when Settings::ZAPMOLCUNO_NB + 18
      return sprintf(base_path +"316.319.322")
    when Settings::ZAPMOLCUNO_NB + 19
      return sprintf(base_path +"317.320.323")
    when Settings::ZAPMOLCUNO_NB + 20 #birdBoss Left
      return sprintf(base_path +"invisible")
    when Settings::ZAPMOLCUNO_NB + 21 #birdBoss middle
      return sprintf(base_path + "BIRDBOSS")
    when Settings::ZAPMOLCUNO_NB + 22 #birdBoss right
      return sprintf(base_path +"invisible")
    when Settings::ZAPMOLCUNO_NB + 23 #sinnohboss left
      return sprintf(base_path +"invisible")
    when Settings::ZAPMOLCUNO_NB + 24 #sinnohboss middle
      return sprintf(base_path +"343.344.345")
    when Settings::ZAPMOLCUNO_NB + 25 #sinnohboss right
      return sprintf(base_path +"invisible")
    when Settings::ZAPMOLCUNO_NB + 25 #cardboard
      return sprintf(base_path +"invisible")
    when Settings::ZAPMOLCUNO_NB + 26 #cardboard
      return sprintf(base_path + "cardboard")
    when Settings::ZAPMOLCUNO_NB + 27 #Triple regi
      return sprintf(base_path + "447.448.449")
      #Triple Kalos 1
    when Settings::ZAPMOLCUNO_NB + 28
      return sprintf(base_path + "479.482.485")
    when Settings::ZAPMOLCUNO_NB + 29
      return sprintf(base_path + "480.483.486")
    when Settings::ZAPMOLCUNO_NB + 30
      return sprintf(base_path + "481.484.487")
    when Settings::ZAPMOLCUNO_NB + 31 #TELEMAUV
      return sprintf(base_path + "000")
    when Settings::ZAPMOLCUNO_NB + 32 #Minior/Solrock/Lunatone (meteor)
      return sprintf(base_path + "498.544.545")
    when Settings::ZAPMOLCUNO_NB + 33 #Minior/Solrock/Lunatone (core)
      return sprintf(base_path + "499.544.545")
    when Settings::ZAPMOLCUNO_NB + 34 #Stunfisk, bruxish, luvdisc
      return sprintf(base_path + "420.469.501")
    else
      return sprintf(base_path + "000")
    end
  end
end
