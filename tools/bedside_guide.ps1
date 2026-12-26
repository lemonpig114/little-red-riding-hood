# Temporary Chinese guide voice for the two lines heard through the door.
$ErrorActionPreference="Stop"
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null=[Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$kind=[Windows.Media.SpeechSynthesis.SpeechSynthesisStream,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$voice=[Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.DisplayName -match 'Kangkang' } | Select-Object -First 1
if(!$voice){throw "Windows Chinese Kangkang voice not found"}
$engine=[Windows.Media.SpeechSynthesis.SpeechSynthesizer]::new()
$engine.Voice=$voice
$engine.Options.SpeakingRate=.88
$engine.Options.AudioPitch=.93
$taskMethod=[System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$target=Join-Path $PSScriptRoot '../exports/dawn/live'
[IO.Directory]::CreateDirectory($target) | Out-Null
try {
    $lines=@('里头有人吗？','听得见，就敲两下。')
    for($i=0;$i -lt $lines.Count;$i++){
        $op=$engine.SynthesizeTextToStreamAsync($lines[$i])
        $source=$taskMethod.MakeGenericMethod($kind).Invoke($null,@($op)).GetAwaiter().GetResult()
        $reader=[System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($source)
        $dest=[IO.File]::Create((Join-Path $target "guide$i.wav"))
        try {$reader.CopyTo($dest)} finally {$dest.Dispose();$reader.Dispose()}
    }
} finally {$engine.Dispose()}
