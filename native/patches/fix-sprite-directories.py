from pathlib import Path
import sys


script = Path(sys.argv[1]) / "Data/Scripts/052_InfiniteFusion/System/HttpCalls.rb"
source = script.read_bytes()
newline = b"\r\n" if b"\r\n" in source else b"\n"
before = newline.join((
    b"def createCustomSpriteFolders()",
    b"  if !Dir.exist?(Settings::CUSTOM_BATTLERS_FOLDER)",
    b"    Dir.mkdir(Settings::CUSTOM_BATTLERS_FOLDER)",
    b"  end",
    b"  if !Dir.exist?(Settings::CUSTOM_BATTLERS_FOLDER_INDEXED)",
    b"    Dir.mkdir(Settings::CUSTOM_BATTLERS_FOLDER_INDEXED)",
    b"  end",
    b"end",
    b"",
))
previous = newline.join((
    b"def createCustomSpriteFolders()",
    b"  require 'fileutils'",
    b"  FileUtils.mkdir_p(Settings::CUSTOM_BATTLERS_FOLDER)",
    b"  FileUtils.mkdir_p(Settings::CUSTOM_BATTLERS_FOLDER_INDEXED)",
    b"  FileUtils.mkdir_p(Settings::CUSTOM_BASE_SPRITE_FOLDER)",
    b"end",
    b"",
))
ordered = newline.join((
    b"def createCustomSpriteFolders()",
    b"  indexed = Settings::CUSTOM_BATTLERS_FOLDER_INDEXED",
    b"  [Settings::CUSTOM_BATTLERS_FOLDER, File.dirname(indexed), indexed,",
    b"   Settings::CUSTOM_BASE_SPRITE_FOLDER].each do |folder|",
    b"    Dir.mkdir(folder) unless Dir.exist?(folder)",
    b"  end",
    b"end",
    b"",
))

after = newline.join((
    b"def createCustomSpriteFolders()",
    b"  indexed = Settings::CUSTOM_BATTLERS_FOLDER_INDEXED",
    b"  [Settings::CUSTOM_BATTLERS_FOLDER, File.dirname(indexed), indexed,",
    b"   Settings::CUSTOM_BASE_SPRITE_FOLDER].each do |folder|",
    b"    path = folder.chomp('/')",
    b"    next if File.directory?(path)",
    b"    begin",
    b"      Dir.mkdir(path)",
    b"    rescue SystemCallError => error",
    b"      # Local sprite imports are optional. Keep existing sprites readable.",
    b'      warn "[sprite folders] #{path}: #{error.message}" unless File.directory?(path)',
    b"    end",
    b"  end",
    b"end",
    b"",
))

for version in (before, previous, ordered):
    if source.count(version) == 1:
        script.write_bytes(source.replace(version, after, 1))
        break
else:
    if source.count(after) != 1:
        raise SystemExit(f"Unexpected sprite initialization in {script}. Review the compatibility patch.")
