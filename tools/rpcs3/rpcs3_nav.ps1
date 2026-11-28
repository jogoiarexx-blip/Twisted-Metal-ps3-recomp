# Drives the reference RPCS3 (portable copy, keyboard handler) to the vehicle-select screen, guided by RPCS3.log file opens.
# Keys are sent ONLY while the RPCS3 game window is the foreground window. Output: log copy + screenshots.
param([string]$Rpcs3Dir="D:\tm_rpcs3_ref100",[string]$Game="E:\01 jogos\Emulador ps3\01 roms\twisted\PS3_GAME",[string]$Out,[int]$MaxSecs=540)
New-Item -ItemType Directory -Force $Out | Out-Null
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;using System.Runtime.InteropServices;using System.Text;
public class K{
 [DllImport("user32.dll")]public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);
 [DllImport("user32.dll")]public static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
 [DllImport("user32.dll")]public static extern void keybd_event(byte vk,byte sc,uint fl,UIntPtr ex);
 [DllImport("user32.dll")]public static extern bool PrintWindow(IntPtr h,IntPtr dc,uint f);
 [DllImport("user32.dll")]public static extern bool GetClientRect(IntPtr h,out RECT r);
 public struct RECT{public int l,t,r,b;}
}
'@
$VK=@{Z=0x5A;Down=0x28;Up=0x26;Return=0x0D}
function Key($k){ $p=Get-Process rpcs3 -ErrorAction SilentlyContinue | Select-Object -First 1; if(-not $p){return $false}
  $h=$p.MainWindowHandle; if($h -eq [IntPtr]::Zero){return $false}
  [K]::SetForegroundWindow($h)|Out-Null; Start-Sleep -Milliseconds 250
  $fg=[K]::GetForegroundWindow(); $pid2=0; [K]::GetWindowThreadProcessId($fg,[ref]$pid2)|Out-Null
  if($pid2 -ne $p.Id){ return $false }                     # never type into another app
  [K]::keybd_event($VK[$k],0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 120; [K]::keybd_event($VK[$k],0,2,[UIntPtr]::Zero); return $true }
function Shot($name){ $p=Get-Process rpcs3 | Select-Object -First 1; $p.Refresh(); $h=$p.MainWindowHandle; $r=New-Object K+RECT; [K]::GetClientRect($h,[ref]$r)|Out-Null
  if($r.r -lt 10){return}; $b=New-Object System.Drawing.Bitmap $r.r,$r.b; $g=[System.Drawing.Graphics]::FromImage($b); $dc=$g.GetHdc(); [K]::PrintWindow($h,$dc,3)|Out-Null; $g.ReleaseHdc($dc); $b.Save("$Out\$name.png"); $b.Dispose() }
$log="$Rpcs3Dir\log\RPCS3.log"; if(Test-Path $log){ Remove-Item $log -ErrorAction SilentlyContinue }
$p=Start-Process "$Rpcs3Dir\rpcs3.exe" -ArgumentList "--no-gui","`"$Game`"" -WorkingDirectory $Rpcs3Dir -PassThru
$sw=[Diagnostics.Stopwatch]::StartNew(); $stage="boot"; $t=0; $notes=@()
function Seen($pat){ if(Test-Path $log){ return (Select-String -Path $log -Pattern $pat -Quiet) } return $false }
while($sw.Elapsed.TotalSeconds -lt $MaxSecs){
  Start-Sleep 2; $now=$sw.Elapsed.TotalSeconds
  if($stage -eq "boot"){ if(Seen "ui\.ltn"){ $stage="menu_wait"; $t=$now; $notes+="[{0:N0}s] ui.ltn opened -> menu soon" -f $now } elseif(($now%7) -lt 2.1 -and $now -gt 40){ Key Z | Out-Null } }
  elseif($stage -eq "menu_wait" -and ($now-$t) -gt 10){ Shot "menu"; if(Key Z){ $notes+="[{0:N0}s] Z (one player)" -f $now; $stage="mode"; $t=$now } }
  elseif($stage -eq "mode" -and ($now-$t) -gt 5){ Shot "mode_select"; Key Down | Out-Null; Start-Sleep 2; if(Key Z){ $notes+="[{0:N0}s] Down,Z (challenge)" -f $now; $stage="setup"; $t=$now } }
  elseif($stage -eq "setup" -and ($now-$t) -gt 6){ Shot "game_setup"; if(Key Z){ $notes+="[{0:N0}s] Z (setup->vehicle select)" -f $now; $stage="veh"; $t=$now } }
  elseif($stage -eq "veh" -and ($now-$t) -gt 12){ Shot "vehicle_select"; $notes+="[{0:N0}s] vehicle select shot" -f $now; $stage="after"; $t=$now }
  elseif($stage -eq "after" -and ($now-$t) -gt 15){ Shot "vehicle_select_2"; break }
}
Copy-Item $log "$Out\RPCS3.log" -ErrorAction SilentlyContinue
if(-not $p.HasExited){ Stop-Process -Id $p.Id -Force }
$notes | Set-Content "$Out\notes.txt"; $notes
