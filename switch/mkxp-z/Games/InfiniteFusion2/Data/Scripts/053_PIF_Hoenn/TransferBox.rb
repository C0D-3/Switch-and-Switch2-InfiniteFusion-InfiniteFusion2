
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

  # Console logs are truncated on every launch. Keep both games' results
  # together without storing player names or Pokémon data in the log.
  def self.linkLog(message)
    game = Settings::KANTO ? "Kanto" : "Hoenn"
    line = "[Transfer V2] #{game} #{message}"
    $stdout.puts(line)
    $stdout.flush
    return unless System.data_directory.to_s.start_with?("sdmc:") || File.directory?("sdmc:/switch/mkxp-z")
    File.open("sdmc:/switch/mkxp-z/transfer_link.log", "ab") { |f| f.puts(line) }
  rescue StandardError
    # Logging must never interrupt a transfer.
  end

  def transferIDs
    @pokemon.map { |p| p&.personalID }
  end

  # Catch PC operations that edit an array directly instead of using []=.
  # Never replace a file that changed independently during this PC session.
  def finishTransferSession(before)
    return unless can_use_transfer_box? && before != transferIDs
    bytes = readTransferFile(transferBoxSavePath)
    disk = bytes && decodeTransferBox(bytes).map { |p| p&.personalID }
    return if disk == transferIDs
    if disk == before || (!disk && before.compact.empty?)
      StorageTransferBox.linkLog("sync on PC close")
      saveTransferBox
    else
      StorageTransferBox.linkLog("conflict on PC close")
      pbMessage(_INTL("The shared file changed. Check transfer_link.log before moving more Pokémon."))
    end
  rescue StandardError => e
    StorageTransferBox.linkLog("PC close failed #{e.class} #{e}")
    pbMessage(_INTL("Could not verify the Transfer Box. Check transfer_link.log."))
  end

  def checkLink
    unless can_use_transfer_box?
      pbMessage(_INTL("Sharing is off for this save. Randomized saves use a local box."))
      return
    end
    path = transferBoxSavePath
    data = readTransferFile(path)
    if !data
      if @pokemon.compact.empty?
        pbMessage(_INTL("No shared file yet. Deposit a Pokémon in the source game first."))
        return
      end
      return unless pbConfirmMessage(_INTL("Create the shared file from this Transfer Box?"))
      writeTransferBox(path)
      data = readTransferFile(path)
    end
    disk = decodeTransferBox(data)
    same = disk.map { |p| p&.personalID } == transferIDs
    StorageTransferBox.linkLog("check count=#{disk.compact.size} match=#{same} path=#{path}")
    if same
      pbMessage(_INTL("Shared file verified. Pokémon in the box: {1}.", disk.compact.size))
    else
      pbMessage(_INTL("The shared file differs from this box. Stop moving Pokémon and back up both saves."))
    end
  rescue StandardError => e
    StorageTransferBox.linkLog("check failed #{e.class} #{e}")
    pbMessage(_INTL("Cannot verify the shared file. Check transfer_link.log."))
  end

  # Read once before the PC builds any icons, including when starting in
  # a normal box. A serialized save slot may contain an older snapshot.
  def loadTransferBoxPokemon
    unless can_use_transfer_box?
      StorageTransferBox.linkLog("local only randomized=#{$game_switches[SWITCH_RANDOMIZED_AT_LEAST_ONCE]} disabled=#{@disabled}")
      return true
    end
    path = transferBoxSavePath
    StorageTransferBox.linkLog("open local=#{@pokemon.compact.size} path=#{path}")
    dir = File.dirname(path)
    Dir.mkdir(dir) unless Dir.exist?(dir)
    bytes = readTransferFile(path)
    if !bytes && readTransferFile(path + ".bak")
      File.rename(path + ".bak", path)
      bytes = readTransferFile(path)
    end
    unless bytes
      StorageTransferBox.linkLog("no shared file")
      return true if @pokemon.compact.empty?
      return false unless pbConfirmMessage(_INTL("No shared Transfer Box was found. Start it with the Pokémon in this save's Transfer Box?"))
      writeTransferBox(path)
      return true
    end
    shared = decodeTransferBox(bytes)
    # Never combine save snapshots automatically: withdrawn Pokémon may
    # already be in a party. Keep displaced entries available for recovery.
    missing = @pokemon.compact.map(&:personalID) - shared.compact.map(&:personalID)
    unless missing.empty?
      snapshot = Marshal.dump(@pokemon)
      n = 0
      loop do
        backup = "#{path}.snapshot.#{n}"
        unless File.exist?(backup)
          File.open(backup, "wb") { |f| f.write(snapshot) }
          raise IOError, "Snapshot verification failed" unless readTransferFile(backup) == snapshot
          break
        end
        break if readTransferFile(backup) == snapshot
        n += 1
      end
    end
    @pokemon = shared
    StorageTransferBox.linkLog("loaded count=#{shared.compact.size} snapshot_missing=#{missing.size}")
    true
  rescue StandardError => e
    StorageTransferBox.linkLog("read failed #{e.class} #{e}")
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
    return false unless can_use_transfer_box?
    writeTransferBox(transferBoxSavePath)
    unless Game.save
      StorageTransferBox.linkLog("game save failed after shared write")
      pbMessage(_INTL("Transfer Box updated, but the game could not save. Save manually before quitting."))
    end
    true
  rescue StandardError => e
    StorageTransferBox.linkLog("save failed #{e.class} #{e}")
    pbMessage(_INTL("Transfer failed. Stop moving Pokémon and check transfer_link.log before quitting."))
    false
  end

  private

  # Use the same device-path IO as File A.rxdata. Only ENOENT means empty.
  def readTransferFile(path)
    File.open(path, "rb") { |f| f.read }
  rescue Errno::ENOENT
    nil
  end

  def decodeTransferBox(bytes)
    box = Marshal.load(bytes)
    unless box.is_a?(Array) && box.size == PokemonBox::BOX_SIZE &&
           box.all? { |p| p.nil? || p.is_a?(Pokemon) }
      raise IOError, "Invalid Transfer Box data"
    end
    box
  end

  def writeTransferBox(path)
    bytes = Marshal.dump(@pokemon)
    temp = path + ".tmp"
    backup = path + ".bak"
    File.open(temp, "wb") { |f| f.write(bytes) }
    raise IOError, "Staging failed" unless readTransferFile(temp) == bytes
    if readTransferFile(path)
      File.delete(backup) if readTransferFile(backup)
      File.rename(path, backup)
      moved = true
    end
    File.rename(temp, path)
    final = readTransferFile(path)
    raise IOError, "Final verification failed" unless final == bytes
    StorageTransferBox.linkLog("verified write count=#{@pokemon.compact.size} bytes=#{bytes.size} path=#{path}")
  rescue StandardError
    File.rename(backup, path) if moved && !readTransferFile(path)
    raise
  end

  def transferBoxSavePath
    root = "sdmc:/switch/mkxp-z/Games"
    unless System.data_directory.to_s.start_with?("sdmc:") || File.directory?(root)
      root = File.expand_path("..", System.data_directory)
    end
    root + "/infinitefusion_common/transfer_pokemon_storage"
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

