# Starts the game with the program in this folder, in its window, and waits for it to end. Started by
# series-x.cmd (the game sees an Xbox Series X) and series-s.cmd (which passes -SeriesS); both hand on
# -Intro, which keeps the game's intro video.
#
# The game's folder is read from game-dir.txt (configure.cmd writes it), the frame-rate cap and the
# stream budget from options.ini, both in the package's folder, at each launch. The shader cache, the
# game's saves and settings, and the log stay there too: cache\, data\, logs\play.log (written anew at
# each launch).
param([switch]$Intro, [switch]$SeriesS, [string]$Test = '')
$ErrorActionPreference = 'Stop'
$bin = $PSScriptRoot
$here = Split-Path -Parent $bin

$gameFile = Join-Path $here 'game-dir.txt'
if (-not (Test-Path $gameFile)) { throw 'no game-dir.txt: run configure.cmd first' }
$gameDir = (Get-Content $gameFile -TotalCount 1).Trim()
$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path $title)) { throw "no game at ${title}: run configure.cmd again" }

# options.ini: `key = value` lines, `;` starts a comment. A key left out keeps the value below.
$ini = Join-Path $here 'options.ini'
$opt = @{ frame_rate = '60'; stream_budget = 'default' }
if (Test-Path $ini) {
    foreach ($line in Get-Content $ini) {
        $t = ($line -replace '[;#].*$', '').Trim()
        if (-not $t) { continue }
        $k, $v = $t -split '=', 2 | ForEach-Object { $_.Trim().ToLowerInvariant() }
        if ($null -eq $v -or -not $opt.ContainsKey($k)) { throw "${ini}: not an option: $line" }
        $opt[$k] = $v
    }
}
if ($opt['frame_rate'] -notin '30', '40', '60') {
    throw "${ini}: frame_rate is 30, 40 or 60, not $($opt['frame_rate'])"
}
if ($opt['stream_budget'] -notmatch '^(default|[1-9][0-9]{0,6})$') {
    throw "${ini}: stream_budget is default or a number of MB (as 2000), not $($opt['stream_budget'])"
}

# Only these switches: none taken over from the shell this is started in.
Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_CACHE_DIR = Join-Path $here 'cache'
$env:LARP_DATA_DIR = Join-Path $here 'data'
$env:LARP_FRAME_RATE = $opt['frame_rate']
$env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
$env:LARP_FSR_PATH = Join-Path $bin 'fsr'
$env:LARP_DS_TRIGGERS = '1'
$env:LARP_PROMPTS = 'auto'
$env:LARP_TRAINER = '1'
# Notebook (i5-13420H 12 threads, 16 GB RAM, RTX 3050 6 GB): 6 workers compiling pipelines
# (the default for 16 GB is 4). Delete the line below to go back to the default.
$env:LARP_PRELOAD_THREADS = '6'
# A draw whose pipeline is not ready waits at most 8 ms per frame instead of freezing the game
# (an object may vanish for a frame). Delete the line below to go back to waiting in full.
$env:LARP_PIPELINE_WAIT_MS = '8'
# Ray tracing off: every ray misses (no ray-traced shadows), the card skips that work.
# Change 'off' to 'on' (or delete the line) to bring ray tracing back.
$env:LARP_RAY_TRACING = 'on'
# Community tests (07/12). Delete a line to go back to the default.
# Per-thread cache for texture lookups: less lock contention between the recording threads.
# $env:LARP_TEXTURE_AT_CACHE = '1'   (off: suspect of the flicker, 07/12)
# DLSS preset E (CNN): lighter than the default M (transformer) on RTX 30 cards.
# $env:LARP_DLSS_PRESET = 'E'   (off: suspect of the flicker, 07/12; default M)
# Keep the audio pages in RAM so sound does not stall when memory is paged out.
$env:LARP_AUDIO_LOCK = '1'
# PR #424 (Kirk Sweeney), ported 07/12: less CPU preparing each frame. Each line is one switch;
# if something looks wrong in the picture, put a # in front of one at a time to find which.
$env:LARP_OPT_ASYNC_COPY = '1'
$env:LARP_OPT_FAST_BIND = '1'
$env:LARP_OPT_FAST_STAND = '1'
$env:LARP_OPT_FAST_VIEWS = '1'
$env:LARP_OPT_ASYNC_RESET = '1'
$env:LARP_OPT_TEX_POOL = '1'
# Keep the world detail (lod_scale, small_cull_threshold in settings.ini) after each load,
# fewer objects for the CPU (from Port Gellhorn). Delete the line to go back.
$env:LARP_LOD_HOLD = '1'
# Test: skip the ray-traced shadow and resolve passes (1,000+ programs, list from
# trustno1-coder/VIctory-NVIDIA via Dathinel/victory-4gb). Delete these lines to bring them back.
# (Off: it removed shadows and reflections for no FPS gain. Remove the # of the two lines below to try again.)
# $rtOff = Join-Path $bin 'rt-off-hashes.txt'
# if (Test-Path $rtOff) { $env:LARP_LEAVE_OUT = (Get-Content $rtOff -Raw).Trim() }
# DLSS frame generation on the RTX 3050 (07/12): Streamline (bin\streamline) + MFG Unlocker
# (bin\mfg), 2x set in F10 and in the Unlocker (Insert opens its menu). About 15 real FPS, 30 on
# screen. Put a # in front of the line below to turn it off. (Keep 1920x1080: 1664x936 gave
# coloured fringes with it.)
$env:LARP_MFG_UNLOCKER = '1'
# Winners of the A/B tests of 08-09/12 (GPU-bound laptop): DLSS at 42% (800x448, between performance and
# ultra performance) and the title's compute work on the graphics queue. The settings.ini got the rest
# (water, particles, reflections, volumetrics low; VRS on; sharpening off).
$env:LARP_UPSCALER_SCALE = '0.42'
$env:LARP_ONE_QUEUE = '1'
# Optional: uncomment for HDR10 output:
# $env:LARP_HDR = '1'

# A/B tests for PR review (teste-*.cmd pass -Test): one change from the setup above, and the
# log kept as logs\play-<test>.log beside play.log.
$exeFile = 'larp.exe'
# settings.ini options a test changes for its run only (the file is copied first and put back after).
$set = @{}
$settingsIni = Join-Path $env:LARP_DATA_DIR '7952987A\settings.ini'
$settingsKept = "$settingsIni.antes-teste"
# A run that did not end here (window closed) left the copy: put it back first.
if (Test-Path -LiteralPath $settingsKept) { Copy-Item -LiteralPath $settingsKept -Destination $settingsIni -Force; Remove-Item -LiteralPath $settingsKept }
switch ($Test) {
    ''         { }
    'base'     { }
    'espera0'  { $env:LARP_PIPELINE_WAIT_MS = '0' }
    'rtoff'    { $env:LARP_RAY_TRACING = 'off' }
    'piso1990' { $opt['stream_budget'] = '1990' }
    # Frame generation: room on the card (streaming at 2000 MB); in F10 pick the generator.
    'fsrfg'    { $opt['stream_budget'] = '2000' }
    # DLSS frame generation on RTX 30 via Streamline (bin\streamline) + MFG Unlocker (bin\mfg).
    'dlssfg'   { $opt['stream_budget'] = '2000'; $env:LARP_MFG_UNLOCKER = '1' }
    # DLSS frame generation with the automatic 2500 MB streaming (2000 left the world loading late)
    # and a 1664x936 output (less for the card to generate, room for the streaming).
    'fg2'      { $env:LARP_MFG_UNLOCKER = '1'; $env:LARP_RESOLUTION = '1664x936' }
    # fg2 at 1080p: tells whether the coloured fringes came from the 936p output or the card's memory.
    'fg3'      { $env:LARP_MFG_UNLOCKER = '1' }
    # larp's own frame generator (any card, little card memory) in place of DLSS-G; no MFG Unlocker.
    # Profiling (Tracy, CPU sampling): larp-tracy.exe; run as administrator, then perfil.cmd.
    'tracy'    { $exeFile = 'larp-tracy.exe' }
    'mvfg'     { $env:LARP_FRAME_GENERATOR = 'mvfg'; Remove-Item env:LARP_MFG_UNLOCKER -ErrorAction SilentlyContinue }
    # A/B for the build of 07/12 night: recording threads at normal priority again.
    'semprio'  { $env:LARP_RECORD_PRIORITY = 'off' }
    # Large heap uploads send only the changed 4 KiB pages (larp-amd #248).
    'dedup'    { $env:RUST_HEAP_DEDUP = '1' }
    # Profile of 07/12: the title's 5 workers saturate the 8 P-core threads while the E-cores idle.
    # free: no thread is bound, Windows spreads them over all 16 threads (P + E).
    'free'     { $env:LARP_CORES = 'free' }
    # v1.2.6 (#2023): the CPU convolution reverb bypassed (less CPU in the audio; changes the sound).
    'semreverb' { $env:LARP_DSP_REVERB = '0' }
    # The new build: v1.2.6-rc.2 + our 11 commits (fork perf/6gb-16gb-v126), beside larp.exe (v1.2.4 + 19).
    'v126'     { $exeFile = 'larp-v1.2.6-perf.exe' }
    # v126 with the CPU reverb bypassed as well.
    'v126semreverb' { $exeFile = 'larp-v1.2.6-perf.exe'; $env:LARP_DSP_REVERB = '0' }
    # Profile-guided build, step 1 (idea from butucas-build): the instrumented exe, slower; play
    # 10 minutes of varied scenes, the counters go to pgo\larp-<pid>.profraw every 20 s.
    'pgotreino' {
        $exeFile = 'larp-pgo-treino.exe'
        $pgoDir = Join-Path $here 'pgo'
        New-Item -ItemType Directory -Force -Path $pgoDir | Out-Null
        $env:LLVM_PROFILE_FILE = Join-Path $pgoDir 'larp-%p.profraw'
    }
    # Step 2: the exe built from those counters.
    'pgo'      { $exeFile = 'larp-v1.2.6-pgo.exe' }
    # GPU A/B (08/12 night): the card works ~60 ms a frame (Tracy card zones), so each of these takes one cost off it.
    # DLSS ultra performance: render 640x368 instead of 960x544 (performance).
    'ultraperf' { $env:LARP_UPSCALER_SCALE = 'ultra performance' }
    # NIS sharpening off (0.6 ms a frame on the card at 0.9).
    'semnis'   { $env:LARP_SHARPENING = 'off' }
    # Reflex boost: holds the card at its highest clock.
    'boost'    { $env:LARP_REFLEX = 'boost' }
    # Measurement only: the card's time by what ran, behind each frame line in the log.
    'cardtimes' { $env:LARP_CARD_TIMES = '1' }
    # v126 + larpcity main of 08/12 (#3986 stage sweep, #3951 DirectStorage, #2586 shadows, #2206 blobs, #3251 SSR).
    # First run translates the shaders again (#2586/#3251 change the translator) and remakes the static-sampler blobs (#2206).
    'v126b'    { $exeFile = 'larp-v1.2.6-perf2.exe' }
    # v126b again with device-removed breadcrumbs (DRED), to find the crash of 09/12.
    'v126bdred' { $exeFile = 'larp-v1.2.6-perf2.exe'; $env:LARP_D3D12_DRED = '1' }
    # The title's compute queues on the graphics host queue (one host queue).
    'umafila'  { $env:LARP_ONE_QUEUE = '1' }
    # The skip of untouched title lists (#1230) off.
    'semskip'  { $env:LARP_OPT_SKIP_UNTOUCHED_LISTS = '0' }
    # GPU tests of 09/12: one option of the title's settings.ini each, put back after the run.
    'escala42'   { $env:LARP_UPSCALER_SCALE = '0.42' }
    'volbaixo'   { $set['volumetrics_quality'] = 'low' }
    'reflbaixo'  { $set['reflection_quality'] = 'low' }
    'vrs'        { $set['vrs_enabled'] = 'on' }
    'asyncon'    { $set['async_compute_enabled'] = 'on' }
    'aguabaixa'  { $set['water_quality'] = 'low' }
    'partbaixo'  { $set['particle_quality'] = 'low' }
    # larp v1.3.0 + our commits (fork perf/6gb-16gb-v130). First run translates the shaders again.
    'v130'     { $exeFile = 'larp-v1.3.0-perf.exe' }
    # v130 + the DXIL passes of #3145 (WIDE and DOM_LOADS too). Translates the shaders again once.
    'shaderopt' { $exeFile = 'larp-v1.3.0-perf.exe'; $env:LARP_SHADER_OPT = '511' }
    # v130 + NVIDIA's native float forms (max/min, legacy product, med3). Translates the shaders again once.
    'hostfloat' { $exeFile = 'larp-v1.3.0-perf.exe'; $env:LARP_HOST_FLOAT = '1' }
    # v130 with the ray tracing counts back in CPU memory (before #2335): the A side of the #2335 A/B.
    'rtcpu'    { $exeFile = 'larp-v1.3.0-perf.exe'; $env:LARP_RT_COUNTS = 'host' }
    default    { throw "not a test: $Test (base, espera0, rtoff, piso1990, fsrfg, dlssfg, fg2, fg3, mvfg, semprio, dedup, tracy, free, semreverb, v126, v126semreverb, pgotreino, pgo, ultraperf, semnis, boost, cardtimes, v126b, v126bdred, umafila, semskip, escala42, volbaixo, reflbaixo, vrs, asyncon, aguabaixa, partbaixo, v130, shaderopt, hostfloat, rtcpu)" }
}

$logs = Join-Path $here 'logs'
New-Item -ItemType Directory -Force $env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs | Out-Null
$log = Join-Path $logs 'play.log'
Set-Location $here
$args_ = @('run', "`"$title`"", '--execute')
if ($SeriesS) { $args_ += @('--console', 'series-s') }
if ($opt['stream_budget'] -ne 'default') { $args_ += @('--stream-budget', $opt['stream_budget']) }
$args_ += '--'
if (-not $Intro) { $args_ += '-skipToIIS' }
# LarpCity build line
$buildFile = Join-Path $here 'BUILD.txt'
if (Test-Path -LiteralPath $buildFile) { Write-Host ((Get-Content -LiteralPath $buildFile -TotalCount 1) + ' - official builds: github.com/larpcity/larp/releases') }
Write-Host "game: $title, as an Xbox Series $(if ($SeriesS) { 'S' } else { 'X' })"
Write-Host "options.ini: $($opt['frame_rate']) frames a second, stream budget $($opt['stream_budget'])"
Write-Host "log:  $log"
if ($Test) { Write-Host "test: $Test" }
if ($set.Count -gt 0) {
    Copy-Item -LiteralPath $settingsIni -Destination $settingsKept -Force
    $txt = [IO.File]::ReadAllText($settingsIni)
    foreach ($k in $set.Keys) {
        $re = "(?m)^" + [regex]::Escape($k) + "\s*=[^\r\n]*"
        if ($txt -notmatch $re) { throw "settings.ini: no line for $k" }
        $txt = [regex]::Replace($txt, $re, "$k = $($set[$k])")
        Write-Host "settings.ini for this run: $k = $($set[$k])"
    }
    [IO.File]::WriteAllText($settingsIni, $txt)
}
try {
    $p = Start-Process -FilePath (Join-Path $bin $exeFile) -ArgumentList $args_ -NoNewWindow -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $null = $p.Handle
    $p.WaitForExit()
} finally {
    if (Test-Path -LiteralPath $settingsKept) {
        Copy-Item -LiteralPath $settingsKept -Destination $settingsIni -Force
        Remove-Item -LiteralPath $settingsKept
        Write-Host "settings.ini put back"
    }
}
Get-Content "$log.err" | Add-Content $log
Remove-Item -LiteralPath "$log.err"
if ($Test) {
    $kept = Join-Path $logs "play-$Test.log"
    Copy-Item -LiteralPath $log -Destination $kept -Force
    Write-Host "test ${Test}: log kept as $kept"
}
Write-Host "exit $($p.ExitCode)"
exit $p.ExitCode
