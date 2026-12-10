param([Parameter(Mandatory)][string]$Original)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
$game="$repo/switch/mkxp-z/Games/InfiniteFusion2".Replace('\','/')
$runtime="$Original/InfiniteFusion-Switch2/fat32"
$fixture=Join-Path $env:TEMP ('HoennSmoke-'+[guid]::NewGuid())
[void][IO.Directory]::CreateDirectory($fixture)
foreach($f in 'Game.exe','Game.ini','x64-msvcrt-ruby310.dll','x64-msvcrt-ruby300.dll','zlib1.dll'){
 Copy-Item -LiteralPath "$Original/$f" -Destination $fixture
}
$result="$fixture/smoke-result.txt".Replace('\','/')
$smoke=Get-Content "$runtime/desktop-smoke.rb" -Raw
$smoke=$smoke.Replace('File.open("smoke-result.txt"',('File.open("'+$result+'"'))
$smoke=$smoke.Replace('root="../../.."','root="."').Replace('staged="../install/switch/mkxp-z/Games/InfiniteFusion/Data/Scripts"','staged=scripts')
$smoke=$smoke.Replace('  loader=BattleSpriteLoader.new',@"
  output.puts "Working folder #{Dir.pwd}"
  raise 'wrong game' unless File.file?("Data/Scripts/000_SharedHoennPack.rb")
  raise 'shared index missing' unless SwitchSprites.roles("68.42")["a"]=="alt"
  raise 'local pack copy' if File.exist?("Graphics/IFPack/Base/25/25.png")
  raise 'shared egg missing' unless Bitmap.new(SwitchSprites.egg(1)).width>0
  raise 'triple selection' unless SwitchSprites.triple_paths("144.145.146").grep(/146i.png/).length==2
  output.puts "PASS sibling indexes, egg and both same-named triples"
  loader=BattleSpriteLoader.new
"@)
$smoke=$smoke.Replace('  prefix="052_InfiniteFusion/Fusion/Sprites"',@"
  output.puts "System.mount available #{System.respond_to?(:mount)}"
  load "Data/Scripts/000_SharedHoennPack.rb"
  output.puts "Mounted #{SharedHoennPack.instance_variable_get(:@mounted).inspect}"
  prefix="052_InfiniteFusion/Fusion/Sprites"
"@)
$script="$fixture/test.rb".Replace('\','/')
[IO.File]::WriteAllText($script,$smoke)
@{customScript=$script;gameFolder=$game;rgssVersion=1;pathCache=$false;enableHires=$false;vsync=$false;dataPathApp="hoenn-test"} | ConvertTo-Json | Set-Content "$fixture/mkxp.json"
$p=Start-Process -FilePath "$fixture/Game.exe" -WorkingDirectory $fixture -WindowStyle Hidden -PassThru
if(!$p.WaitForExit(40000)){$p.Kill();throw "Test timed out $fixture"}
Get-Content $result
if(!(Select-String -LiteralPath $result -Pattern '^PASS Windows mkxp')){throw "Test failed $fixture"}
Copy-Item $result "$repo/verification/hoenn/shared-rendering.txt"
