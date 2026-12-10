require ARGV.shift
module GameData
  class Species; end
end
def species(path)
  Marshal.load(Encryption.xor(File.binread(path))).values.uniq.filter_map do |record|
    number = record.instance_variable_get(:@id_number)
    next unless (1..576).cover?(number)
    [number, record.instance_variable_get(:@id)]
  end.sort.to_h
end
original, hoenn = ARGV.map { |path| species(path) }
abort "Incomplete base species table" unless original.size == 576 && hoenn.size == 576
changes = original.keys.reject { |id| original[id] == hoenn[id] }
abort "Different species IDs: #{changes.map { |id| [id, original[id], hoenn[id]] }.inspect}" unless changes.empty?
puts "All 576 original and Hoenn base IDs map to identical species symbols."
