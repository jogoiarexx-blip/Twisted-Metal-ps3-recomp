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
function Peek($n){ $p=Get-Process rpcs3 -ErrorAction SilentlyContinue | Select-Object -First 1; if($p){ & (Join-Path $PSScriptRoot 'rpcs3_peek.ps1') -Out "$Out\peek_$n.txt" -ProcId $p.Id } }
$log="$Rpcs3Dir\log\RPCS3.log"; if(Test-Path $log){ Remove-Item $log -ErrorAction SilentlyContinue }
$p=Start-Process "$Rpcs3Dir\rpcs3.exe" -ArgumentList "--no-gui","`"$Game`"" -WorkingDirectory $Rpcs3Dir -PassThru
$sw=[Diagnostics.Stopwatch]::StartNew(); $stage="boot"; $t=0; $notes=@(); $peekScript=Join-Path $PSScriptRoot 'rpcs3_peek.ps1'
# UI state is read from guest memory (vtable scan); the RPCS3 log is locked exclusively while running.
function UiNow(){ $pp=Get-Process rpcs3 -ErrorAction SilentlyContinue | Select-Object -First 1; if(-not $pp){return ""}; $f="$Out\_st.txt"; & $peekScript -Out $f -ProcId $pp.Id -Quick; if(Test-Path $f){ return (Get-Content $f -Raw) } return "" }
$lastZ=0
while($sw.Elapsed.TotalSeconds -lt $MaxSecs){
  Start-Sleep 2; $now=$sw.Elapsed.TotalSeconds
  $ui=UiNow; if($ui -ne $lastUi){ $notes+=("[{0:N0}s] ui: {1}" -f $now,$ui.Trim()); $lastUi=$ui }
  if($stage -eq "boot"){
    if($ui -match "MainMenu" -and $ui -match "IntroMovie"){ $stage="menu_wait"; $t=$now }
    elseif($now -gt 40 -and ($now-$lastZ) -gt 7){ if(Key Z){ $lastZ=$now } } }
  elseif($stage -eq "menu_wait" -and ($now-$t) -gt 8){ Shot "menu"; Peek "menu"; Start-Sleep 1; Peek "menu_b"; if(Key Z){ $notes+="[{0:N0}s] Z (one player)" -f $now; $stage="mode"; $t=$now } }
  elseif($stage -eq "mode" -and $ui -match "ModeSelect" -and ($now-$t) -gt 4){ Shot "mode_select"; Peek "mode"; Key Down | Out-Null; Start-Sleep 2; if(Key Z){ $notes+="[{0:N0}s] Down,Z (challenge)" -f $now; $stage="setup"; $t=$now } }
  elseif($stage -eq "setup" -and ($now-$t) -gt 6){ Shot "game_setup"; if(Key Z){ $notes+="[{0:N0}s] Z (setup->vehicle select)" -f $now; $stage="veh"; $t=$now } }
  elseif($stage -eq "veh" -and $ui -match "VehicleSelect" -and ($now-$t) -gt 10){ Shot "vehicle_select"; Peek "veh"; $notes+="[{0:N0}s] vehicle select peek" -f $now; $stage="after"; $t=$now }
  elseif($stage -eq "after" -and ($now-$t) -gt 10){ Shot "vehicle_select_2"; Peek "veh_b"; break }
}
if(-not $p.HasExited){ Stop-Process -Id $p.Id -Force }
Start-Sleep 2
try{ $fs=[IO.File]::Open($log,"Open","Read","ReadWrite"); $o=[IO.File]::Create("$Out\RPCS3.log"); $fs.CopyTo($o); $o.Close(); $fs.Close() }catch{ $notes+="log copy failed: $_" }
$notes | Set-Content "$Out\notes.txt"; $notes
