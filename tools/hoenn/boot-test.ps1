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
$smoke=(Get-Content "$PSScriptRoot/boot-test.rb" -Raw).Replace("__RESULT__",$result)
$archive=wsl -d kali-linux -- ruby -rzlib -e 'print Marshal.load(File.binread(ARGV.first)).map{|i,n,s|[i,n,Zlib::Inflate.inflate(s)]}.inspect' Hoenn/InfiniteFusion2/Data/Scripts.rxdata
$smoke=$smoke.Replace('Marshal.load(File.binread("Data/Scripts.rxdata"))',$archive).Replace('Zlib::Inflate.inflate(compressed)','compressed')
$script="$fixture/test.rb".Replace('\','/')
[IO.File]::WriteAllText($script,$smoke)
@{customScript=$script;gameFolder=$game;rgssVersion=1;pathCache=$false;enableHires=$false;vsync=$false;dataPathApp="infinitefusion-hoenn"} | ConvertTo-Json | Set-Content "$fixture/mkxp.json"
$p=Start-Process -FilePath "$fixture/Game.exe" -WorkingDirectory $fixture -WindowStyle Hidden -PassThru
if(!$p.WaitForExit(40000)){$p.Kill();throw "Test timed out $fixture"}
Get-Content $result
if(!(Select-String -LiteralPath $result -Pattern '^PASS Hoenn boot')){throw "Test failed $fixture"}
Copy-Item $result "$repo/verification/hoenn/hoenn-boot.txt"



