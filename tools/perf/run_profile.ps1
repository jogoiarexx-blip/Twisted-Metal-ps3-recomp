# Run profiles for twistedmetal.exe.
#   -Profile Release     : GAMEPLAY. Quiet logs (PS3_VERBOSE=0), no tracing env, no artificial wakes. Use for FPS numbers.
#   -Profile Diagnostic  : RESEARCH. PS3_VERBOSE=1 plus whatever -Extra "K=V,K=V" asks for (SPU_ATOM_AUTO, EVT_WAIT_R31, ...).
# Measured 2026-11-28 (menu, same exe): redirected stderr + verbose = ~2.5 fps, quiet = ~39 fps.
param([ValidateSet("Release","Diagnostic")][string]$Profile="Release",[string]$Exe="D:\Twisted metal\twistedmetal.exe",
      [string]$Cwd=".",[int]$Secs=100,[string]$Extra="")
$diag=@("SPU_ATOM_AUTO","SPU_ATOM_AUTO_IMG","SPU_ATOM_FULL","SPU_ATOM_EA","SPU_ATOMTRACE","PPU_WWATCH","EVT_WAIT_R31","PPU_STWCX_COH_ALWAYS","EVT_SEM_FORCE","EVT_PUSHLOG","EVT_RECV_KICK","PS3_SAMPLE","PS3_WAITBT","PPU_CASWATCH","TM_TRACE","TM_FRAME_COUNTERS","RSX_DRAW_CSV","LD_DRAW_DUMP","LD_HLSL_DUMP")
if($Profile -eq "Release"){ foreach($k in $diag){ Remove-Item "Env:$k" -ErrorAction SilentlyContinue }; $env:PS3_VERBOSE="0"
  Remove-Item Env:TM_FORCEWORLD,Env:TM_LOADDONE -ErrorAction SilentlyContinue }
else { $env:PS3_VERBOSE="1"; foreach($kv in ($Extra -split ",")){ if($kv -match "^(\w+)=(.*)$"){ Set-Item "Env:$($Matches[1])" $Matches[2] } } }
New-Item -ItemType Directory -Force $Cwd | Out-Null
$p=Start-Process $Exe -WorkingDirectory $Cwd -RedirectStandardOutput "$Cwd\out.log" -RedirectStandardError "$Cwd\err.log" -PassThru
Start-Sleep $Secs; if(!$p.HasExited){$p.Kill()}; Start-Sleep 1
Select-String -Path "$Cwd\err.log","$Cwd\out.log" -Pattern "^\[fps\]" | Select-Object -Last 5 | %{$_.Line}
