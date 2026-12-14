
class PokemonGlobalMetadata
  attr_accessor :seen_transfer_box_tutorial
end

def transferBoxTutorial
  pbMessage(_INTL("This is the \\C[1]Transfer Box\\C[0]."))
  pbMessage(_INTL("This box can be used to transfer Pokémon between \\C[1]Pokémon Infinite Fusion\\C[0] and \\C[1]Pokémon Infinite Fusion: Hoenn\\C[0] or between savefiles."))
  pbMessage(_INTL("Any Pokémon that is placed in this box will be accessible from every savefile of either game. You can deposit or withdraw Pokémon just like you would for any other box."))
end

class StorageTransferBox < PokemonBox
  TRANSFER_BOX_NAME = _INTL("Transfer Box")
  TRANSFER_BOX_NAME_DISABLED = _INTL("Transfer Box (Off)")

  def initialize()
    super(TRANSFER_BOX_NAME,PokemonBox::BOX_SIZE)
    @pokemon = []
    @background = "transfer"
    @disabled= false
    for i in 0...PokemonBox::BOX_SIZE
      @pokemon[i] = nil
    end
    if can_use_transfer_box?
      loadTransferBoxPokemon
    else
      pbMessage(_INTL("The Transfer Box is disabled because your savefile is flagged as randomized. You can still use it as a normal PC box, but the Pokémon you put in it won't be available in your other savefiles"))
    end
  end

  def can_use_transfer_box?
    return !$game_switches[SWITCH_RANDOMIZED_AT_LEAST_ONCE] && !@disabled
  end

  def setDisabled
    unless @disabled
      @name = TRANSFER_BOX_NAME_DISABLED
      pbMessage(_INTL("\\C[2]The Transfer Box is disabled because your savefile is flagged as randomized. You can still use it as a normal PC box, but the Pokémon you put in it won't be available in your other savefiles"))
    end
    @disabled= true
  end

  # Read once before the PC builds any icons, including when starting in
  # a normal box. A serialized save slot may contain an older snapshot.
  def loadTransferBoxPokemon
    return true unless can_use_transfer_box?
    path = transferBoxSavePath
    dir = File.dirname(path)
    Dir.mkdir(dir) unless Dir.exist?(dir)
    File.rename(path + ".bak", path) if !File.exist?(path) && File.exist?(path + ".bak")
    unless File.exist?(path)
      return true if @pokemon.compact.empty?
      return false unless pbConfirmMessage(_INTL("No shared Transfer Box was found. Start it with the Pokémon in this save's Transfer Box?"))
      writeTransferBox(path)
      return true
    end
    shared = Marshal.load(File.binread(path))
    unless shared.is_a?(Array) && shared.size == PokemonBox::BOX_SIZE &&
           shared.all? { |p| p.nil? || p.is_a?(Pokemon) }
      raise IOError, "Invalid Transfer Box data"
    end
    # Never combine save snapshots automatically: withdrawn Pokémon may
    # already be in a party. Keep displaced entries available for recovery.
    missing = @pokemon.compact.map(&:personalID) - shared.compact.map(&:personalID)
    unless missing.empty?
      snapshot = Marshal.dump(@pokemon)
      n = 0
      loop do
        backup = "#{path}.snapshot.#{n}"
        unless File.exist?(backup)
          File.binwrite(backup, snapshot)
          raise IOError, "Snapshot verification failed" unless File.binread(backup) == snapshot
          break
        end
        break if File.binread(backup) == snapshot
        n += 1
      end
    end
    @pokemon = shared
    echoln "Loaded Transfer Box from #{path}"
    true
  rescue StandardError => e
    echoln "Transfer Box read failed: #{e}"
    pbMessage(_INTL("Could not read the shared Transfer Box. Check the SD card and back up the box before retrying."))
    false
  end

  def []=(i,value)
    return unless value.nil? || value.is_a?(Pokemon)
    return if check_is_duplicate(value)
    @pokemon[i] = value
    if can_use_transfer_box?
      saveTransferBox
    end
  end


  # If you have a pokemon has the same id as the one you're trying to deposit /withdraw, then
  # blocked
  def check_is_duplicate(box_pokemon)
    return false unless box_pokemon.is_a?(Pokemon)
    used_ids = []
    $Trainer.party.each { |pokemon|
      used_ids << pokemon.personalID
    }
    $PokemonStorage.boxes.each { |box|
      box.pokemon.each { |pokemon|
        used_ids << pokemon.personalID if pokemon.is_a?(Pokemon)
      }
    }
    $PokemonGlobal.daycare.each { |daycare_data|
      pokemon = daycare_data[0]
      used_ids << pokemon.personalID if pokemon
    }

    if used_ids.count(box_pokemon.personalID) > 1
      pbPlayBuzzerSE
      pbMessage(_INTL("This Pokémon cannot be transferred."))
      return true
    end
    return false
  end

  def saveTransferBox
    return unless can_use_transfer_box?
    path = transferBoxSavePath
    writeTransferBox(path)
    echoln "Transfer box saved to #{path}"
    pbMessage(_INTL("Transfer Box updated, but the game could not save. Save manually before quitting.")) unless Game.save
  rescue StandardError => e
    echoln "Transfer Box save failed: #{e}"
    pbMessage(_INTL("Transfer failed. Stop moving Pokémon and check the SD card before saving or quitting."))
  end

  private

  def writeTransferBox(path)
    bytes = Marshal.dump(@pokemon)
    temp = path + ".tmp"
    backup = path + ".bak"
    File.binwrite(temp, bytes)
    raise IOError, "Transfer Box verification failed" unless File.binread(temp) == bytes
    if File.exist?(path)
      File.delete(backup) if File.exist?(backup)
      File.rename(path, backup)
    end
    File.rename(temp, path)
  rescue StandardError
    File.rename(backup, path) if backup && !File.exist?(path) && File.exist?(backup)
    raise
  end

  def transferBoxSavePath
    # Ruby treats sdmc:/ as relative on POSIX. Don't expand a device path.
    root = "sdmc:/switch/mkxp-z/Games"
    unless System.data_directory.to_s.start_with?("sdmc:") || File.directory?(root)
      root = File.expand_path("..", System.data_directory)
    end
    File.join(root, "infinitefusion_common", "transfer_pokemon_storage")
  end

  def isAvailableWallpaper?
    return true
  end

end

#Never add more than 1, it would just be a copy
def addPokemonStorageTransferBox()
  already_has = false
  $PokemonStorage.boxes.each do|box|
    already_has = true if box.is_a?(StorageTransferBox)
  end

  unless already_has
    $PokemonStorage.boxes << StorageTransferBox.new
  else
    echoln "Player already has transfer box - not adding"
  end
end

def verifyTransferBoxAutosave()
  if !$game_temp.transfer_box_autosave
    confirmed = pbConfirmMessage(_INTL("Moving Pokémon in and out of the transfer box will save the game automatically. Is this okay?"))
    $game_temp.transfer_box_autosave=true if confirmed
    return confirmed
  end
  return true
end



# class PokemonStorageScreen
#   alias pokemonStorageScreen_pbWithdraw pbWithdraw
#   def pbWithdraw(pokemon,heldpkmn)
#     box = @storage[@storage.currentBox]
#     if box.is_a?(StorageTransferBox) && box.can_use_transfer_box?
#       return unless check_withdrawable(pokemon)
#     end
#     pokemonStorageScreen_pbWithdraw(pokemon,heldpkmn)
#   end
# end

