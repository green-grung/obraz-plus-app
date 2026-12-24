# Serves the prebuilt web version of Obraz+ (obraz_app\build\web) on localhost
# and opens it in the default browser. Needs nothing but Windows PowerShell.
param(
  [string]$Root = (Join-Path $PSScriptRoot 'obraz_app\build\web'),
  [int]$Port = 8090,
  [switch]$NoBrowser
)

$rootFull = [IO.Path]::GetFullPath($Root)
if (-not (Test-Path (Join-Path $rootFull 'index.html'))) {
  Write-Host "Web build not found: $rootFull\index.html"
  Write-Host "Build it first (run.bat -> 5) or copy the obraz_app\build\web folder here."
  exit 1
}

$types = @{
  '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript'; '.mjs' = 'text/javascript'
  '.json' = 'application/json'; '.wasm' = 'application/wasm'; '.png' = 'image/png'
  '.jpg' = 'image/jpeg'; '.svg' = 'image/svg+xml'; '.otf' = 'font/otf'; '.ttf' = 'font/ttf'
  '.css' = 'text/css'; '.ico' = 'image/x-icon'; '.symbols' = 'application/octet-stream'
}

$listener = $null
for ($p = $Port; $p -lt $Port + 30; $p++) {
  $l = New-Object System.Net.HttpListener
  $l.Prefixes.Add("http://localhost:$p/")
  try { $l.Start(); $listener = $l; $Port = $p; break } catch { $l.Close() }
}
if (-not $listener) { Write-Host "No free port in $Port..$($Port + 29)"; exit 1 }

$url = "http://localhost:$Port/"
Write-Host ""
Write-Host "  Obraz+ is running at $url"
Write-Host "  Close this window (or press Ctrl+C) to stop."
Write-Host ""
if (-not $NoBrowser) { Start-Process $url }

while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  $res = $ctx.Response
  try {
    $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/').Replace('/', '\')
    $file = [IO.Path]::GetFullPath([IO.Path]::Combine($rootFull, $rel))
    if (-not $file.StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) {
      $res.StatusCode = 403
    } else {
      if (Test-Path $file -PathType Container) { $file = Join-Path $file 'index.html' }
      if (-not (Test-Path $file -PathType Leaf)) { $file = Join-Path $rootFull 'index.html' }
      $bytes = [IO.File]::ReadAllBytes($file)
      $ext = [IO.Path]::GetExtension($file).ToLower()
      $res.ContentType = $(if ($types.ContainsKey($ext)) { $types[$ext] } else { 'application/octet-stream' })
      $res.Headers.Add('Cache-Control', 'no-store')
      $res.ContentLength64 = $bytes.Length
      $res.OutputStream.Write($bytes, 0, $bytes.Length)
    }
  } catch {
    try { $res.StatusCode = 500 } catch {}
  } finally {
    try { $res.Close() } catch {}
  }
}
