# Ruby's File/Dir APIs see physical paths. Bitmap uses the game's PhysFS namespace.
module SharedHoennPack
  VIRTUAL = "Graphics/IFPack"
  SD = "sdmc:/switch/mkxp-z/Games/InfiniteFusion"
  GAME = File.directory?("#{SD}/Graphics/IFPack") ? SD : "../InfiniteFusion"
  ROOT = "#{GAME}/Graphics/IFPack"
  INDEX = "#{GAME}/Data/IFPack"
  ART = %w[Base Fusion Other LegacyBase].freeze
  @mounted = {}

  def self.mount
    ART.each do |category|
      next if @mounted[category]
      source = "#{ROOT}/#{category}"
      next unless File.directory?(source)
      begin
        # Never rebuild the engine's recursive cache for a sprite mount.
        System.mount(source, "#{VIRTUAL}/#{category}", false)
        @mounted[category] = true
      rescue StandardError => e
        warn "[Hoenn] Cannot mount #{source}: #{e.class} #{e.message}"
      end
    end
  end

  def self.shared?(path)
    path.is_a?(String) && path.start_with?("#{VIRTUAL}/") && ART.include?(path.split("/",4)[2])
  end

  def self.physical(path)
    return path unless shared?(path)
    path.sub(VIRTUAL, ROOT)
  end

  def self.file?(path)
    return false unless path
    return false if shared?(path) && !@mounted[path.split("/",4)[2]]
    File.file?(physical(path))
  end
end
SharedHoennPack.mount
