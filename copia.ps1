<#
.SYNOPSIS
  Copia de seguridad con versiones de las carpetas que elijas, sin instalar nada (usa robocopy de Windows).

.DESCRIPTION
  - Cada copia va a una carpeta con fecha: DESTINO\2026-12-19_2100\<nombre de la carpeta>.
  - Guarda solo las últimas -Versiones copias y borra las más viejas (solo dentro de DESTINO).
  - Excluye por defecto node_modules, .git, cachés y temporales.
  - Deja un registro de cada copia en DESTINO\registro.txt.
  - Con -Programar crea una tarea de Windows para que se haga sola cada día.

.EXAMPLE
  .\copia.ps1 -Origen "$env:USERPROFILE\Documents","$env:USERPROFILE\Pictures" -Destino "E:\Copias"
  .\copia.ps1 -Origen "$env:USERPROFILE\Documents" -Destino "E:\Copias" -Versiones 10 -Programar -Hora 22:00
  .\copia.ps1 -Destino "E:\Copias" -Listar
#>
param(
  [string[]]$Origen,
  [Parameter(Mandatory)][string]$Destino,
  [int]$Versiones = 7,
  [string[]]$Excluir = @('node_modules', '.git', '__pycache__', '.cache', 'Temp', '$RECYCLE.BIN'),
  [switch]$Programar,
  [string]$Hora = '21:00',
  [switch]$Listar
)

$ErrorActionPreference = 'Stop'
$patron = '^\d{4}-\d{2}-\d{2}_\d{4}$'

function Get-Copias { Get-ChildItem -LiteralPath $Destino -Directory -ErrorAction SilentlyContinue | Where-Object Name -match $patron | Sort-Object Name }

if ($Listar) {
  $c = Get-Copias
  if (-not $c) { Write-Host 'Todavía no hay copias.'; return }
  foreach ($x in $c) {
    $mb = [math]::Round(((Get-ChildItem -LiteralPath $x.FullName -Recurse -File | Measure-Object Length -Sum).Sum) / 1MB, 1)
    Write-Host ("{0}   {1,8} MB" -f $x.Name, $mb)
  }
  return
}

if (-not $Origen) { throw 'Indica al menos una carpeta en -Origen.' }
foreach ($o in $Origen) { if (-not (Test-Path -LiteralPath $o -PathType Container)) { throw "No existe la carpeta de origen: $o" } }
$destFull = [IO.Path]::GetFullPath($Destino)
foreach ($o in $Origen) {
  $oFull = [IO.Path]::GetFullPath($o).TrimEnd('\') + '\'
  if (($destFull.TrimEnd('\') + '\').StartsWith($oFull, [StringComparison]::OrdinalIgnoreCase)) { throw "El destino no puede estar dentro de lo que copias: $o" }
}

if ($Programar) {
  $script = $MyInvocation.MyCommand.Path
  $orig = ($Origen | ForEach-Object { "`"$_`"" }) -join ','
  $arg = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`" -Origen $orig -Destino `"$Destino`" -Versiones $Versiones"
  $accion = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
  $disparador = New-ScheduledTaskTrigger -Daily -At $Hora
  $ajustes = New-ScheduledTaskSettingsSet -StartWhenAvailable
  Register-ScheduledTask -TaskName 'Copia de seguridad diaria' -Action $accion -Trigger $disparador -Settings $ajustes -Description 'Copia con versiones' -Force | Out-Null
  Write-Host "Listo: copia diaria a las $Hora en '$Destino' (se guardan $Versiones versiones)."
  Write-Host "Para quitarla: Unregister-ScheduledTask -TaskName 'Copia de seguridad diaria'"
  return
}

New-Item -ItemType Directory -Force -Path $Destino | Out-Null
$sello = (Get-Date).ToString('yyyy-MM-dd_HHmm')
$carpetaCopia = Join-Path $Destino $sello
$log = Join-Path $Destino 'registro.txt'
$inicio = Get-Date
$errores = 0

foreach ($o in $Origen) {
  $nombre = Split-Path ([IO.Path]::GetFullPath($o).TrimEnd('\')) -Leaf
  $dst = Join-Path $carpetaCopia $nombre
  $args = @($o, $dst, '/E', '/R:1', '/W:1', '/NP', '/NFL', '/NDL', '/NJH', '/NJS', '/XJ')
  if ($Excluir) { $args += '/XD'; $args += $Excluir }
  & robocopy @args | Out-Null
  # robocopy: 0-7 = bien, 8 o más = hubo errores
  if ($LASTEXITCODE -ge 8) { $errores++; Add-Content $log "$sello  ERROR copiando $o (código $LASTEXITCODE)" }
}

$archivos = (Get-ChildItem -LiteralPath $carpetaCopia -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum)
$mb = [math]::Round($archivos.Sum / 1MB, 1)
$seg = [int]((Get-Date) - $inicio).TotalSeconds
Add-Content $log "$sello  $($archivos.Count) archivos, $mb MB, $seg s, errores: $errores"

# borrar versiones viejas (solo carpetas con formato de fecha, dentro de DESTINO)
$todas = @(Get-Copias)
if ($todas.Count -gt $Versiones) {
  $todas | Select-Object -First ($todas.Count - $Versiones) | ForEach-Object {
    Remove-Item -LiteralPath $_.FullName -Recurse -Force
    Add-Content $log "$sello  borrada la versión antigua $($_.Name)"
  }
}

Write-Host "Copia hecha en $carpetaCopia : $($archivos.Count) archivos, $mb MB, $seg s. Errores: $errores."
if ($errores) { exit 1 }
