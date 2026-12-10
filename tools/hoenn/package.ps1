$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
$root=Join-Path $repo 'switch/mkxp-z/Games/InfiniteFusion2'
$report=Join-Path $repo 'verification/hoenn'
$dest=Join-Path $report 'InfiniteFusion2-Hoenn.zip'
if(Test-Path "$root/Graphics/IFPack/Base"){throw "Unexpected duplicate pack"}
if(Test-Path $dest){throw "Archive already exists"}
$prefix='switch/mkxp-z/Games/InfiniteFusion2/'
$archive=[IO.Compression.ZipFile]::Open($dest,[IO.Compression.ZipArchiveMode]::Create)
try {
 foreach($file in [IO.Directory]::EnumerateFiles($root,'*','AllDirectories')){
   $relative=[IO.Path]::GetRelativePath($root,$file).Replace('\','/')
   [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$file,$prefix+$relative,[IO.Compression.CompressionLevel]::Fastest)
 }
} finally {$archive.Dispose()}
$archive=[IO.Compression.ZipFile]::OpenRead($dest)
$log=[IO.StreamWriter]::new("$report/hoenn-files.tsv")
try {
 $log.WriteLine("RelativePath"+[char]9+"SHA256")
 foreach($entry in $archive.Entries){
  $f=[IO.File]::OpenRead((Join-Path $repo $entry.FullName))
  $z=$entry.Open()
  try{
    $a=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($f))
    $b=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($z))
    if($a -ne $b){throw $entry.FullName}
    $log.WriteLine($entry.FullName+[char]9+$a)
  } finally {$f.Dispose();$z.Dispose()}
 }
 Write-Output "Verified $($archive.Entries.Count) ZIP entries"
} finally {$archive.Dispose();$log.Dispose()}
Get-FileHash $dest | Format-List Hash,Path
