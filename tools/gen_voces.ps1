param([string]$Lista, [string]$Salida)
# Genera un WAV por línea de diálogo con las voces de Windows (Sabina y Raúl, es-MX).
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media.SpeechSynthesis, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Esperar($op, [Type]$tipo) {
    $t = $asTask.MakeGenericMethod($tipo).Invoke($null, @($op))
    $t.Wait() | Out-Null
    $t.Result
}
$voces = @{}
foreach ($v in [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices) {
    if ($v.DisplayName -like '*Sabina*') { $voces['Sabina'] = $v }
    if ($v.DisplayName -like '*Raul*') { $voces['Raul'] = $v }
}
New-Item -ItemType Directory -Force $Salida | Out-Null
$items = Get-Content -Raw -Encoding UTF8 $Lista | ConvertFrom-Json
$sint = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$n = 0
foreach ($it in $items) {
    $ruta = Join-Path $Salida $it.archivo
    if (Test-Path $ruta) { continue }
    $sint.Voice = $voces[$it.voz]
    $sint.Options.AudioPitch = [double]$it.tono
    $sint.Options.SpeakingRate = [double]$it.rapidez
    $flujo = Esperar ($sint.SynthesizeTextToStreamAsync($it.texto)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
    $lector = New-Object Windows.Storage.Streams.DataReader($flujo.GetInputStreamAt(0))
    $tam = [uint32]$flujo.Size
    $null = Esperar ($lector.LoadAsync($tam)) ([uint32])
    $bytes = New-Object byte[] $tam
    $lector.ReadBytes($bytes)
    [System.IO.File]::WriteAllBytes($ruta, $bytes)
    $n++
}
"Generadas: $n"
