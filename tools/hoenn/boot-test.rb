begin
  log=File.open("__RESULT__","w")
  log.sync=true
  archive=Marshal.load(File.binread("Data/Scripts.rxdata"))
  archive.each do |id,name,compressed|
    code=Zlib::Inflate.inflate(compressed)
    if name=="Main"
      code=code.sub('eval(code, nil, f)', 'code = code.split(/^loop do$/).first if f == "999_Main.rb"; eval(code, nil, f)')
      raise "Test stop missing" unless code.include?('999_Main.rb')
    end
    eval(code,TOPLEVEL_BINDING,name)
  end
  raise "Game ID" unless Settings::HOENN && !Settings::KANTO
  log.puts "Hoenn scripts loaded #{Settings::HOENN_VERSION_NUMBER}"
  Game.initialize
  log.puts "Game initialized, start map #{$data_system.start_map_id}"
  raise "index" unless $game_temp.base_sprites_list[25].include?("a") && $game_temp.custom_sprites_list[:B42H68].include?("a")
  log.puts "Shared indexes loaded #{$game_temp.custom_sprites_list.size} fusions"
  log.puts "Save path #{System.data_directory}"
  log.puts "PASS Hoenn boot to Game.initialize"
rescue Exception=>e
  log.puts "#{e.class} #{e.message}\n#{e.backtrace.first(12).join("\n")}"
ensure
  log.close
end
