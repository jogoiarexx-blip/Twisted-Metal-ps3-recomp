# Read-only peek into the guest memory of a running RPCS3 (same user, ReadProcessMemory). Finds the guest base by the
# ELF header at guest 0x10000, then dumps the scene entity table (0x01A00000, count byte at 0x01A05C94) and the objects
# it points to. Writes text to -Out. Nothing is written into the emulator.
param([string]$Out,[int]$ProcId=0,[uint32]$Table=0x01A00000,[uint32]$CountAddr=0x01A05C94,[int]$MaxEntries=48,[int]$ObjLen=0x120,[switch]$Quick,[uint32]$DumpAddr=0,[int]$DumpLen=0)
Add-Type -TypeDefinition @'
using System;using System.Runtime.InteropServices;using System.Collections.Generic;
public class MemPeek{
 [DllImport("kernel32.dll")]public static extern IntPtr OpenProcess(uint a,bool i,int pid);
 [DllImport("kernel32.dll")]public static extern bool ReadProcessMemory(IntPtr h,UIntPtr a,byte[] b,UIntPtr n,out UIntPtr r);
 [DllImport("kernel32.dll")]public static extern UIntPtr VirtualQueryEx(IntPtr h,UIntPtr a,out MBI m,UIntPtr l);
 [StructLayout(LayoutKind.Sequential)]public struct MBI{public UIntPtr Base,AllocBase;public uint AllocProt;public ushort pad1,pad2;public UIntPtr Size;public uint State,Protect,Type;public uint pad3;}
 public static IntPtr H; public static ulong Base;
 public static bool Open(int pid){ H=OpenProcess(0x0410,false,pid); return H!=IntPtr.Zero; }
 public static byte[] Rd(ulong a,int n){ var b=new byte[n]; UIntPtr r; if(!ReadProcessMemory(H,(UIntPtr)a,b,(UIntPtr)n,out r)||(int)r!=n) return null; return b; }
 public static bool FindBase(){
  ulong a=0x10000; MBI m; var sz=(UIntPtr)Marshal.SizeOf(typeof(MBI));
  while(a<0x7FFFFFFF0000UL){
   if(VirtualQueryEx(H,(UIntPtr)a,out m,sz)==UIntPtr.Zero) break;
   ulong b=(ulong)m.Base, s=(ulong)m.Size;
   if(m.State==0x1000 && s>=0x10000){
     // guest 0x10000 = ELF header; candidate base = region start (region may start at base+0x10000 or at base)
     foreach(ulong cb in new ulong[]{b-0x10000,b}){
       var h=Rd(cb+0x10000,4);
       if(h!=null&&h[0]==0x7F&&h[1]==0x45&&h[2]==0x4C&&h[3]==0x46){ var t=Rd(cb+0x00CEF690,4); if(t!=null){ Base=cb; return true; } }
     }
   }
   a=b+s; if(s==0) break;
  }
  return false; }
 public static string Scan(uint[] vts,string[] names){
  var found=new Dictionary<string,int>(); var chunk=0x10000;
  for(ulong g=0x00010000UL; g<0x30000000UL; g+=(ulong)chunk){
   var b=Rd(Base+g,chunk); if(b==null) continue;
   for(int i=0;i<=chunk-4;i+=4){ if(b[i]!=0) continue; uint w=(uint)(b[i]<<24|b[i+1]<<16|b[i+2]<<8|b[i+3]);
     for(int k=0;k<vts.Length;k++) if(vts[k]==w){ int c; found.TryGetValue(names[k],out c); found[names[k]]=c+1; } }
  }
  var r=""; foreach(var kv in found) r+=kv.Key+"="+kv.Value+" "; return r; }
 public static uint U32(ulong g){ var b=Rd(Base+g,4); if(b==null) return 0xDEADDEAD; return (uint)(b[0]<<24|b[1]<<16|b[2]<<8|b[3]); }
}
'@
if($ProcId -eq 0){ $ProcId=(Get-Process rpcs3 | Select-Object -First 1).Id }
if(-not [MemPeek]::Open($ProcId)){ "open failed" | Set-Content $Out; exit 1 }
if(-not [MemPeek]::FindBase()){ "guest base not found" | Set-Content $Out; exit 2 }
if($Quick){
  $vt=[uint32[]](0xCEF490,0xCEF290,0xCEF310,0xCEF390,0xCEF410,0xCEF4E8,0xCF0420,0xCEF690,0xCF0020,0xCED630,0xCEFB90,0xCED4B0)
  $nm=[string[]]('Legal0','Legal1','Legal2','Legal3','Legal4','Legal5','IntroMovie','MainMenu','ModeSelect','GameSetup','VehicleSelect','Cinema')
  ([MemPeek]::Scan($vt,$nm)) | Set-Content $Out -Encoding utf8; exit 0 }
if($DumpAddr){ $bb=[MemPeek]::Rd([MemPeek]::Base+$DumpAddr,$DumpLen); if(-not $bb){ 'read failed' | Set-Content $Out; exit 3 }
  $L=for($o=0;$o -lt $DumpLen;$o+=16){ $e=[Math]::Min($o+15,$DumpLen-1); '{0:X8}: {1}' -f ($DumpAddr+$o),(($bb[$o..$e]|%{$_.ToString('X2')}) -join ' ') }
  $L | Set-Content $Out -Encoding utf8; exit 0 }
$sb=New-Object System.Text.StringBuilder
[void]$sb.AppendLine(("guest base = 0x{0:X}" -f [MemPeek]::Base))
$cnt=[MemPeek]::Rd([MemPeek]::Base+$CountAddr,4)
[void]$sb.AppendLine(("(note: lbz at count addr reads the FIRST byte of the BE word) count word @0x{0:X8} = {1}" -f $CountAddr,(($cnt|%{$_.ToString('X2')}) -join ' ')))
[void]$sb.AppendLine(("vtable@frameobj 0x011D7960 = 0x{0:X8}" -f [MemPeek]::U32(0x011D7960)))

[void]$sb.AppendLine(("table @0x{0:X8}, first {1} slots:" -f $Table,$MaxEntries))
for($i=0;$i -lt $MaxEntries;$i++){
  $p=[MemPeek]::U32($Table+4*$i)
  $line="  [{0,2}] -> 0x{1:X8}" -f $i,$p
  if($p -ge 0x10000 -and $p -lt 0x40000000){
    $v=[MemPeek]::U32($p); $f8c=[MemPeek]::Rd([MemPeek]::Base+$p+0x8C,4)
    if($f8c){ $line+=("  vt=0x{0:X8} +8C={1}" -f $v,(($f8c|%{$_.ToString('X2')}) -join '')) }
  }
  [void]$sb.AppendLine($line)
}
[void]$sb.AppendLine("--- object dumps (slots with count>i or +8C==4) ---")
for($i=0;$i -lt $MaxEntries;$i++){
  $p=[MemPeek]::U32($Table+4*$i)
  if($p -lt 0x10000 -or $p -ge 0x40000000){continue}
  $f8c=[MemPeek]::Rd([MemPeek]::Base+$p+0x8C,4)
  if($f8c -and ($i -lt [int]$cnt[3] -or $f8c[3] -eq 4)){
    $b=[MemPeek]::Rd([MemPeek]::Base+$p,$ObjLen); if($b -eq $null){continue}
    [void]$sb.AppendLine(("obj[{0}] @0x{1:X8}" -f $i,$p))
    for($o=0;$o -lt $ObjLen;$o+=16){ [void]$sb.AppendLine(("  +{0:X3}: {1}" -f $o,(($b[$o..($o+15)]|%{$_.ToString('X2')}) -join ' '))) }
  }
}
$sb.ToString() | Set-Content $Out -Encoding utf8
