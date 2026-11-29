# Usage: sample_threads.ps1 -Exe <path> -Cwd <dir> -Warm 70 -Secs 12 -Out <file>
# Starts the game, waits -Warm s, samples every thread for -Secs (suspend/RIP/stack scan), writes top leaf + exe return addrs
# per thread. Resolve exe+0xNNN with tools/perf/resolve_map.py <twistedmetal.map> <off>...
param([string]$Exe,[string]$Cwd,[int]$Warm=70,[int]$Secs=12,[string]$Out)
$src=@'
using System;using System.Collections.Generic;using System.Diagnostics;using System.Runtime.InteropServices;using System.Linq;using System.Threading;
public class TS2{
 [DllImport("kernel32.dll")]static extern IntPtr OpenThread(int a,bool b,uint id);
 [DllImport("kernel32.dll")]static extern uint SuspendThread(IntPtr h);
 [DllImport("kernel32.dll")]static extern uint ResumeThread(IntPtr h);
 [DllImport("kernel32.dll")]static extern bool CloseHandle(IntPtr h);
 [DllImport("kernel32.dll")]static extern bool GetThreadContext(IntPtr h,IntPtr ctx);
 [DllImport("kernel32.dll")]static extern bool ReadProcessMemory(IntPtr p,ulong a,byte[] b,int n,out int r);
 [DllImport("kernel32.dll")]static extern IntPtr OpenProcess(int a,bool b,int pid);
 public static string Run(int pid,int secs,Dictionary<long,string> exp){
  var proc=Process.GetProcessById(pid); IntPtr hp=OpenProcess(0x1F0FFF,false,pid);
  var leaf=new Dictionary<uint,Dictionary<string,int>>(); var from=new Dictionary<uint,Dictionary<string,int>>(); var tot=new Dictionary<uint,int>();
  long exeBase=(long)proc.MainModule.BaseAddress; long exeEnd=exeBase+proc.MainModule.ModuleMemorySize; long ntBase=0,ntSize=0;
  foreach(ProcessModule m in proc.Modules) if(m.ModuleName.ToLower()=="ntdll.dll"){ntBase=(long)m.BaseAddress;ntSize=m.ModuleMemorySize;}
  var sorted=exp.OrderBy(k=>k.Key).ToList(); var sw=Stopwatch.StartNew(); IntPtr ctx=Marshal.AllocHGlobal(0x4D0+16); long al=((long)ctx+15)&~15L;
  while(sw.Elapsed.TotalSeconds<secs){ proc.Refresh();
   foreach(ProcessThread t in proc.Threads){ IntPtr ht=OpenThread(0x1FFFFF,false,(uint)t.Id); if(ht==IntPtr.Zero)continue;
    if(SuspendThread(ht)!=0xFFFFFFFF){
     for(int i=0;i<0x4D0;i++)Marshal.WriteByte((IntPtr)(al+i),0); Marshal.WriteInt32((IntPtr)(al+0x30),0x10001F);
     if(GetThreadContext(ht,(IntPtr)al)){ long rsp=Marshal.ReadInt64((IntPtr)(al+0x98)); long rip=Marshal.ReadInt64((IntPtr)(al+0xF8));
      string l; if(rip>=ntBase&&rip<ntBase+ntSize){ long off=rip-ntBase; string nm="?"; foreach(var kv in sorted){ if(kv.Key<=off) nm=kv.Value; else break;} l="ntdll!"+nm; } else if(rip>=exeBase&&rip<exeEnd) l="exe+0x"+(rip-exeBase).ToString("X"); else l="other";
      var cs=new List<string>(); byte[] b=new byte[4096]; int r; if(ReadProcessMemory(hp,(ulong)rsp,b,b.Length,out r)){ for(int i=0;i+8<=r&&cs.Count<3;i+=8){ long v=BitConverter.ToInt64(b,i); if(v>exeBase&&v<exeEnd) cs.Add("exe+0x"+(v-exeBase).ToString("X")); } }
      string c=cs.Count==0?"-":string.Join(" < ",cs);
      uint id=(uint)t.Id; if(!leaf.ContainsKey(id)){leaf[id]=new Dictionary<string,int>();from[id]=new Dictionary<string,int>();tot[id]=0;}
      leaf[id][l]=(leaf[id].ContainsKey(l)?leaf[id][l]:0)+1; from[id][c]=(from[id].ContainsKey(c)?from[id][c]:0)+1; tot[id]++; }
     ResumeThread(ht);} CloseHandle(ht);} Thread.Sleep(3);}
  var sb=new System.Text.StringBuilder();
  foreach(var id in tot.Keys.OrderByDescending(k=>leaf[k].Where(x=>!x.Key.Contains("Wait")&&!x.Key.Contains("Alert")).Sum(x=>x.Value))){
   int nonwait=leaf[id].Where(x=>!x.Key.Contains("Wait")&&!x.Key.Contains("Alert")).Sum(x=>x.Value); if(nonwait<tot[id]/10) continue;
   sb.AppendLine("tid "+id+" samples "+tot[id]+" nonwait "+nonwait);
   foreach(var k in leaf[id].OrderByDescending(k=>k.Value).Take(4)) sb.AppendLine("   leaf "+k.Value+" "+k.Key);
   foreach(var k in from[id].OrderByDescending(k=>k.Value).Take(5)) sb.AppendLine("   from "+k.Value+" "+k.Key);}
  return sb.ToString(); } }
'@
Add-Type -TypeDefinition $src -Language CSharp
$bytes=[IO.File]::ReadAllBytes("C:\Windows\System32\ntdll.dll")
$pe=[BitConverter]::ToInt32($bytes,0x3C); $dd=$pe+24+112; $expRva=[BitConverter]::ToInt32($bytes,$dd)
$secOff=$pe+24+[BitConverter]::ToInt16($bytes,$pe+20); $ns=[BitConverter]::ToInt16($bytes,$pe+6)
function R2O($rva){ for($i=0;$i -lt $ns;$i++){ $s=$secOff+40*$i; $va=[BitConverter]::ToInt32($bytes,$s+12); $sz=[BitConverter]::ToInt32($bytes,$s+8); $ro=[BitConverter]::ToInt32($bytes,$s+20); if($rva -ge $va -and $rva -lt $va+$sz){return $rva-$va+$ro} } }
$eo=R2O $expRva; $nn=[BitConverter]::ToInt32($bytes,$eo+24); $fa=R2O ([BitConverter]::ToInt32($bytes,$eo+28)); $na=R2O ([BitConverter]::ToInt32($bytes,$eo+32)); $oa=R2O ([BitConverter]::ToInt32($bytes,$eo+36))
$exp=New-Object 'System.Collections.Generic.Dictionary[long,string]'
for($i=0;$i -lt $nn;$i++){ $no=R2O ([BitConverter]::ToInt32($bytes,$na+4*$i)); $e=$no; while($bytes[$e] -ne 0){$e++}; $name=[Text.Encoding]::ASCII.GetString($bytes,$no,$e-$no); $ord=[BitConverter]::ToInt16($bytes,$oa+2*$i); $rv=[BitConverter]::ToInt32($bytes,$fa+4*$ord); $exp[[long]$rv]=$name }
$p=Start-Process $Exe -WorkingDirectory $Cwd -RedirectStandardOutput "$Cwd\out.log" -RedirectStandardError "$Cwd\err.log" -PassThru
Start-Sleep $Warm
$res=[TS2]::Run($p.Id,$Secs,$exp); $p.Kill()
$res | Out-File $Out -Encoding utf8
