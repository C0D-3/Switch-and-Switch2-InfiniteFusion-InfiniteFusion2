using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Threading.Tasks;
using System.Threading;

public static class FullBuild {
 class Item { public string From,Hash,Duplicate,Kind; public Item(string f,string h,string k){From=f;Hash=h;Kind=k;} }
 static string Sha(string path){using(var f=File.OpenRead(path))return Convert.ToHexString(SHA256.HashData(f));}
 public static void Assemble(string project,string destination,string sourcePack){
 string report=Path.Combine(destination,"verification");
 Directory.CreateDirectory(report);
 string stage=Path.Combine(project,"sd-test"),fat=Path.Combine(project,"fat32"),overlay=Path.Combine(fat,"install");
 string graphics=@"switch\mkxp-z\Games\InfiniteFusion\Graphics\";
 string packed=graphics+@"IFPack\";
 string card=@"F:\switch\mkxp-z\Games\InfiniteFusion\Graphics\IFPack\";
 var files=new Dictionary<string,Item>(StringComparer.OrdinalIgnoreCase);
 var original=new Dictionary<string,Item>(StringComparer.OrdinalIgnoreCase);
 foreach(var line in File.ReadLines(Path.Combine(fat,"manifest.tsv")).Skip(1)){
  var x=line.Split('\t'); if(x.Length!=5||!x[1].StartsWith(card)||x[2]!=x[3]||x[2].Length!=64)throw new InvalidDataException(line);
  var rel=Path.GetRelativePath(sourcePack,x[0]);if(rel.StartsWith("..")||Path.IsPathRooted(rel))throw new InvalidDataException(rel);
  var item=new Item(x[0],x[2],"pack");
  files.Add(packed+x[1].Substring(card.Length),item);
  original.Add(rel,item);
 }
 foreach(var line in File.ReadLines(Path.Combine(fat,"legacy-hashes.tsv"))){
  var x=line.Split('|');if(!x[1].StartsWith(card+@"LegacyBase\"))throw new InvalidDataException(line);
  var n=Path.GetFileName(x[1]);
  var from=Path.Combine(stage,graphics,@"Other\BaseSprites",n);
  if(!File.Exists(from))from=Path.Combine(sourcePack,@"Other\BaseSprites",n);
  files.Add(packed+x[1].Substring(card.Length),new Item(from,x[0],"legacy"));
 }
 foreach(var f in Directory.EnumerateFiles(stage,"*",SearchOption.AllDirectories)){
  string rel=Path.GetRelativePath(stage,f);
  if(rel.StartsWith(graphics+"__MACOSX\\")||Path.GetFileName(f)==".DS_Store")continue;
  string sub=rel.StartsWith(graphics)?rel.Substring(graphics.Length):"";
  // Identical sprites in the old flat folders are already represented by the manifest.
  if((Path.GetDirectoryName(sub)==@"CustomBattlers"||Path.GetDirectoryName(sub)==@"Other\BaseSprites") && original.TryGetValue(sub,out Item same)){
    same.Duplicate=f;continue;
  }
  files.Add(rel,new Item(f,null,"game"));
 }
 foreach(var line in File.ReadLines(Path.Combine(fat,"install-files.tsv")).Skip(1)){
  var x=line.Split('\t');var rel=x[0].Replace('/','\\');
  if(!rel.StartsWith(@"switch\"))throw new InvalidDataException(rel);
  files[rel]=new Item(Path.Combine(overlay,rel),x[2].ToUpperInvariant(),"runtime");
 }
 foreach(var d in Directory.EnumerateDirectories(stage,"*",SearchOption.AllDirectories)){
 var r=Path.GetRelativePath(stage,d);
 if(!r.StartsWith(graphics+"__MACOSX"))Directory.CreateDirectory(Path.Combine(destination,r));
 }
 foreach(var d in files.Keys.Select(p=>Path.GetDirectoryName(p)).Distinct(StringComparer.OrdinalIgnoreCase))Directory.CreateDirectory(Path.Combine(destination,d));
 Console.WriteLine("Planned "+files.Count+" independent files.");
 int copied=0,existing=0,count=0;
 var errors=new ConcurrentBag<string>();
 using(var w=new StreamWriter(Path.Combine(report,"build-files.tsv"))){
 w.WriteLine("RelativePath\tBytes\tSHA256\tGroup");
 Parallel.ForEach(files,new ParallelOptions{MaxDegreeOfParallelism=10},kv=>{
 try{
 var item=kv.Value;var dst=Path.GetFullPath(Path.Combine(destination,kv.Key));
 if(!dst.StartsWith(Path.Combine(destination,"switch")+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase))throw new IOException(dst);
 string expected=item.Hash??Sha(item.From);
 bool present=File.Exists(dst);
 if(!present)File.Copy(item.From,dst,false);
 if(Sha(dst)!=expected)throw new IOException("Destination hash mismatch");
 if(item.Duplicate!=null && Sha(item.Duplicate)!=expected)throw new IOException("Older staged sprite differs: "+item.Duplicate);
 if(present)Interlocked.Increment(ref existing);else Interlocked.Increment(ref copied);
 lock(w){w.WriteLine(kv.Key+"\t"+new FileInfo(dst).Length+"\t"+expected+"\t"+item.Kind);if(++count%10000==0){w.Flush();Console.WriteLine("Verified "+count+" / "+files.Count);}}
 }catch(Exception e){errors.Add(kv.Key+"\t"+e.Message);}
 });
 }
 File.WriteAllLines(Path.Combine(report,"errors.txt"),errors);
 if(errors.Count!=0)throw new Exception(errors.Count+" errors; see errors.txt");
 var tree=new DirectoryInfo(Path.Combine(destination,"switch"));
 int peak=tree.GetFileSystemInfos().Length;long actual=0,totalBytes=0;
 foreach(var d in tree.EnumerateDirectories("*",SearchOption.AllDirectories).Prepend(tree)){
 int n=0;foreach(var e in d.EnumerateFileSystemInfos()){n++;if(e is FileInfo f){actual++;totalBytes+=f.Length;}}peak=Math.Max(peak,n);
 if(n>=5000)throw new Exception("Oversized directory "+d.FullName+" "+n);
 }
 if(actual!=files.Count)throw new Exception("Unexpected file count "+actual);
 string summary="Verified "+count+" files, "+totalBytes+" bytes. Copied "+copied+", identical "+existing+", errors "+errors.Count+". Maximum directory entries "+peak+".\n"+string.Join("\n",files.Values.GroupBy(i=>i.Kind).Select(g=>g.Key+" "+g.Count()));
 File.WriteAllText(Path.Combine(report,"summary.txt"),summary);Console.WriteLine(summary);
 }
}
