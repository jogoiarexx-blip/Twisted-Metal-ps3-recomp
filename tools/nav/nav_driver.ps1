# State-aware navigation TEST TOOL (not part of the production loop).
# Observes the active UiState vtable published by the game (TM_NAV_STATE, observation-only) and answers through the
# original cellPad path (PAD_FILE). Never calls changeState, never forces a world, never relies on a fixed timeline:
# every step waits for the game to be READY (state stable for -Dwell s) and CONFIRMS the response (state change or
# in-game tick) before moving on; unanswered presses are retried, then the run is reported BLOCKED.
param([string]$Exe="D:\Twisted metal\twistedmetal.exe",[string]$Cwd="",[int]$MaxSecs=420,[double]$Dwell=4.5,
      [string]$Report="",[string]$Shot="",[string]$StopAt="",[string]$Gate="",[int]$ModeCursor=2,[string]$Until="game",[int]$KeepAlive=20,[double]$StopDwell=3.5)
if(-not $Cwd){ $Cwd=Join-Path $env:TEMP "tm_nav_run" }
New-Item -ItemType Directory -Force $Cwd | Out-Null
$st="$Cwd\nav_state.txt"; $pf="$Cwd\pad.txt"; Remove-Item $st,$pf -ErrorAction SilentlyContinue; Set-Content $pf "" 
foreach($k in "TM_FORCEWORLD","TM_LOADDONE","TM_FE_AUTO_LOBBY","TM_AUTO_CAMPAIGN","PAD_SCRIPT","PAD_AUTOPRESS"){ Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
$env:TM_NAV_STATE=$st; $env:PAD_FILE=$pf; $env:PAD_ALWAYS_CHANGE="1"; $env:PAD_FORCE_FOCUS="1"; $env:PS3_VERBOSE=$(if($env:NAV_PS3_VERBOSE){$env:NAV_PS3_VERBOSE}else{"0"})
$env:RSX_LIVE_DRAW="1"; $env:GCM_SUBCH1_3D="1"; $env:TM_SKIP_BANKUNLOAD="1"; $env:TM_BRB_SILENT="1"; $env:TM_BRB_PARK="1"; $env:TM_BRB_ACK="1"
$env:TM_JQ_WORKERS="4"; $env:TM_VIDEO_MODES="2,1"; $env:TM_RSX_W="1280"; $env:TM_RSX_H="720"
$BTN=@{CROSS="0x4000";DOWN="0x0040";UP="0x0010";START="0x0008"}
$names=@{ "0x00CEF490"="Legal_Health";"0x00CEF290"="Legal_1";"0x00CEF310"="Legal_2";"0x00CEF390"="Legal_3";"0x00CEF410"="Legal_4";"0x00CEF4E8"="Legal_ESRB";
 "0x00CF0420"="IntroMovie";"0x00CEF690"="MainMenu";"0x00CF0020"="ModeSelect";"0x00CED630"="GameSetup";"0x00CEFB90"="VehicleSelect";"0x00CF0628"="TitlePressStart" }
# per-state script: list of buttons pressed (with 1.2 s spacing) once the state is stable
$plan=@{ "Legal_Health"=@("CROSS");"Legal_1"=@("CROSS");"Legal_2"=@("CROSS");"Legal_3"=@("CROSS");"Legal_4"=@("CROSS");"Legal_ESRB"=@("CROSS");
 "IntroMovie"=@("CROSS");"TitlePressStart"=@("START");"MainMenu"=@("CROSS");"ModeSelect"=@("CROSS");"GameSetup"=@("CROSS");"VehicleSelect"=@("CROSS") }
function Press($b){ Set-Content $pf "$($BTN[$b]) 3" -NoNewline }

function Take-Shot($proc,$path){ Add-Type -AssemblyName System.Drawing -ErrorAction SilentlyContinue
  Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public class PW{[DllImport("user32.dll")]public static extern bool PrintWindow(IntPtr h,IntPtr dc,uint f);[DllImport("user32.dll")]public static extern bool GetClientRect(IntPtr h,out RECT r);public struct RECT{public int l,t,r,b;}}' -ErrorAction SilentlyContinue
  $proc.Refresh(); $h=$proc.MainWindowHandle; if($h -eq [IntPtr]::Zero){ return }
  $r=New-Object PW+RECT; [PW]::GetClientRect($h,[ref]$r) | Out-Null; $w=$r.r; $hh=$r.b; if($w -lt 10){ return }
  $bmp=New-Object System.Drawing.Bitmap $w,$hh; $g=[System.Drawing.Graphics]::FromImage($bmp); $dc=$g.GetHdc(); [PW]::PrintWindow($h,$dc,3) | Out-Null; $g.ReleaseHdc($dc); $g.Dispose(); $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose() }
function ReadState{ try{ $t=(Get-Content $st -ErrorAction Stop -Raw).Trim() -split " "; if($t.Count -ge 7 -and $t[0] -eq "S"){ return @{vt=$t[1];cursor=[int]$t[2];tick=[int]$t[3];uiseq=[int]$t[4];seq=[int]$t[5]} } }catch{}; return $null }
$p=Start-Process $Exe -WorkingDirectory $Cwd -RedirectStandardOutput "$Cwd\out.log" -RedirectStandardError "$Cwd\err.log" -PassThru -ErrorAction Stop
$sw=[Diagnostics.Stopwatch]::StartNew(); $log=@(); $lastUi=-1; $stableSince=0.0; $cur=""; $tries=0; $result="TIMEOUT"
$presses=0; $lastPress=-99.0; $idx=0; $cursor=-2; $curAt=0.0; $lastCross=-99.0
while($sw.Elapsed.TotalSeconds -lt $MaxSecs){
  if($p.HasExited){ $result="EXITED"; break }
  Start-Sleep -Milliseconds 100
  $s=ReadState; if(-not $s){ continue }
  $now=$sw.Elapsed.TotalSeconds
  if($s.tick -gt 0){ $log+="[{0,6:N1}s] IN-GAME Game::update tick {1}" -f $now,$s.tick; $result="REACHED_GAME"; break }
  if($s.uiseq -ne $lastUi){ $lastUi=$s.uiseq
     $nm=$names[$s.vt]; if(-not $nm){ $nm=$s.vt }
     $log+="[{0,6:N1}s] state -> {1} ({2})" -f $now,$nm,$s.vt; $cur=$nm; $idx=0; $tries=0; $stableSince=$now; $cursor=-2 }
  if($s.cursor -ne $cursor -and $s.cursor -ge 0){ $cursor=$s.cursor; $curAt=$now; $log+="[{0,6:N1}s]   cursor -> {1}" -f $now,$cursor }
  if($StopAt -and $cur -eq $StopAt -and ($now-$stableSince) -gt $StopDwell){
     if($Gate){ Set-Content $Gate "1"; Start-Sleep 4; Remove-Item $Gate -ErrorAction SilentlyContinue }
     if($Shot){ Take-Shot $p $Shot }; $result="STOPPED_AT $StopAt"; break }
  if(($now-$stableSince) -lt $Dwell){ continue }           # not ready yet (state must be stable)
  if(($now-$lastPress) -lt 1.5){ continue }
  if($cur -eq "ModeSelect"){                               # closed loop on the real cursor (UiState+0x220): ModeCursor (2 = CHALLENGE)
     if($cursor -lt 0 -or ($now-$curAt) -lt 1.0){ continue }
     if($cursor -lt $ModeCursor){ Press "DOWN"; $log+="[{0,6:N1}s]   press DOWN (cursor {1})" -f $now,$cursor }
     else { if(($now-$lastCross) -lt 8){ continue }; $lastCross=$now; Press "CROSS"; $log+="[{0,6:N1}s]   press CROSS (cursor {1})" -f $now,$cursor }
     $lastPress=$now; $presses++; continue }
  $steps=$plan[$cur]; if(-not $steps){ continue }
  if($idx -lt $steps.Count){ Press $steps[$idx]; $log+="[{0,6:N1}s]   press {1} in {2}" -f $now,$steps[$idx],$cur; $idx++; $lastPress=$now; $presses++ }
  elseif(($now-$lastPress) -gt 7){ if($tries -ge 6){ $result="BLOCKED in $cur"; break }; $tries++; $idx=[Math]::Max(0,$steps.Count-1); $log+="[{0,6:N1}s]   no response, retry #{1} in {2}" -f $now,$tries,$cur }
}
$fps=(Select-String -Path "$Cwd\err.log" -Pattern "^\[fps\]" -ErrorAction SilentlyContinue | Select-Object -Last 3 | %{$_.Line}) -join "; "
if(-not $p.HasExited){ if($KeepAlive -gt 0 -and $result -eq "REACHED_GAME"){ Start-Sleep $KeepAlive }; if($Shot -and -not $p.HasExited){ Take-Shot $p $Shot }; $p.Kill(); $p.WaitForExit(8000) | Out-Null; Start-Sleep 2 }
$out=@("NAV RESULT: $result in {0:N0}s, presses=$presses" -f $sw.Elapsed.TotalSeconds) + $log + @("last fps: $fps")
if($Report){ $out | Set-Content $Report }; $out
