# Arranca DEUNA en modo demostración: API con PostgreSQL embebido + datos ficticios,
# y la app Flutter en Chrome. No requiere instalar PostgreSQL ni configurar claves.
#
# Uso (desde la raíz del repo):   .\scripts\demo.ps1
# Para reiniciar los datos ficticios: borrar backend\.demo-db y volver a ejecutar.

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root "backend"
$frontend = Join-Path $root "frontend"

Write-Host "1/2 Iniciando la API (perfil demo) en http://localhost:8080 ..." -ForegroundColor Cyan
$api = Start-Process -FilePath (Join-Path $backend "mvnw.cmd") `
  -ArgumentList "-q", "spring-boot:run", "-Dspring-boot.run.profiles=demo" `
  -WorkingDirectory $backend -PassThru -WindowStyle Minimized

$ready = $false
for ($i = 0; $i -lt 180; $i++) {
  try {
    $health = Invoke-RestMethod -Uri "http://localhost:8080/actuator/health" -TimeoutSec 2
    if ($health.status -eq "UP") { $ready = $true; break }
  } catch { }
  Start-Sleep -Seconds 1
}
if (-not $ready) {
  Write-Host "La API no respondió en 3 minutos. Revisá la ventana de Maven." -ForegroundColor Red
  exit 1
}
Write-Host "API lista. Documentación: http://localhost:8080/swagger-ui.html" -ForegroundColor Green

Write-Host "2/2 Abriendo la app en Chrome (puerto 5173) ..." -ForegroundColor Cyan
Write-Host "Cuentas ficticias (contraseña DeunaDemo2026):" -ForegroundColor Yellow
Write-Host "  Cliente: cliente@demo.deuna.cr"
Write-Host "  Dueño:   dueno.la-esquina@demo.deuna.cr"
Write-Host "  Admin:   admin@demo.deuna.cr"
Push-Location $frontend
try {
  flutter run -d chrome --web-port 5173 --dart-define=DEUNA_API_URL=http://localhost:8080
} finally {
  Pop-Location
  Write-Host "Deteniendo la API ..." -ForegroundColor Cyan
  Stop-Process -Id $api.Id -ErrorAction SilentlyContinue
}
