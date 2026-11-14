# Gera os .rbz em dist/ (um .rbz é um .zip com o carregador e as pastas na raiz).
#   powershell -ExecutionPolicy Bypass -File scripts\empacotar.ps1

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$raiz = Split-Path $PSScriptRoot -Parent
$plugins = Join-Path $raiz 'plugins'
$dist = Join-Path $raiz 'dist'
New-Item -ItemType Directory $dist -Force | Out-Null

$pacotes = @{
  'esquadrias-mf.rbz'   = @('mf_janela_parametrica.rb', 'mf_janela_parametrica', 'mf_paleta')
  'oitao-telhados.rbz'  = @('mf_oitao_telhados.rb', 'mf_oitao_telhados', 'mf_paleta')
}

foreach ($nome in $pacotes.Keys) {
  $destino = Join-Path $dist $nome
  if (Test-Path $destino) { Remove-Item $destino }
  $zip = [System.IO.Compression.ZipFile]::Open($destino, 'Create')
  try {
    foreach ($item in $pacotes[$nome]) {
      $caminho = Join-Path $plugins $item
      $arquivos = if (Test-Path $caminho -PathType Container) {
        Get-ChildItem $caminho -Recurse -File | Where-Object { $_.FullName -notmatch '\\(tests|__pycache__)\\' -and $_.Extension -ne '.py' }
      } else { Get-Item $caminho }
      foreach ($a in $arquivos) {
        $relativo = $a.FullName.Substring($plugins.Length + 1).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $a.FullName, $relativo) | Out-Null
      }
    }
  } finally { $zip.Dispose() }
  '{0}  {1:N0} KB' -f $nome, ((Get-Item $destino).Length / 1KB)
}
