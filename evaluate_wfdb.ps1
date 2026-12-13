# Evaluate existing .qrs files. No MATLAB rerun or changes to the detectors.
param([string]$Bin)

$ErrorActionPreference = 'Stop'
function Resolve-WfdbTool($name) {
    if ($Bin) { return (Resolve-Path -LiteralPath (Join-Path $Bin $name)).Path }
    $tool = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$tool) { throw "Cannot find $name. Add the WFDB bin directory to PATH or specify -Bin." }
    return $tool.Path
}

$bxb = Resolve-WfdbTool 'bxb.exe'
$sumstats = Resolve-WfdbTool 'sumstats.exe'
$datasets = [ordered]@{mit = 'mit-bih-arrhythmia'; ltst = 'long-term-st'}
$counts = @{mit = 48; ltst = 86}

function Invoke-QrsComparison($dataset, $variant, $protocol) {
    $data = $datasets[$dataset]
    $records = @(Get-ChildItem -LiteralPath $data -Filter '*.hea' -File | Sort-Object Name)
    if ($records.Count -ne $counts[$dataset]) { throw "Unexpected record count in $data" }

    # bxb appends rows, so each comparison needs fresh input files for sumstats.
    $name = "$protocol-$dataset-$variant"
    $beats = "$work/$name-beats.txt"
    $shutdown = "$work/$name-shutdown.txt"
    $env:WFDB = "$data output/$variant"
    $options = @()
    if ($protocol -eq 'full') { $options = @('-f', '0') }

    foreach ($record in $records) {
        $id = $record.BaseName
        if (!(Test-Path "$data/$id.atr") -or !(Test-Path "output/$variant/$id.qrs") -or
            (Test-Path "$data/$id.qrs")) { throw "Missing or ambiguous annotation for $variant/$id" }
        # Windows PowerShell can turn the expected -f 0 warning into a terminating error.
        $ErrorActionPreference = 'Continue'
        $log = & $bxb -r $id -a atr qrs @options -l $beats $shutdown 2>&1
        $ErrorActionPreference = 'Stop'
        if ($LASTEXITCODE -ne 0) { throw "bxb failed for $id. $log" }
        foreach ($line in $log) {
            if ($protocol -ne 'full' -or "$line" -notmatch 'nonstandard comparison selected') {
                throw "Unexpected bxb output for $id. $line"
            }
        }
    }

    $report = & $sumstats $beats
    if ($LASTEXITCODE -ne 0) { throw "sumstats failed for $beats" }
    $missed = & $sumstats $shutdown
    if ($LASTEXITCODE -ne 0) { throw "sumstats failed for $shutdown" }
    foreach ($table in @($report[-1], $missed[-1])) {
        if ($table -ne "Summary of results from $($records.Count) records") {
            throw "Incomplete report for $name. $table"
        }
    }
    for ($i = 0; $i -lt $records.Count; $i++) {
        $id = $records[$i].BaseName
        if (($report[$i+1].Trim() -split '\s+')[0] -ne $id -or
            ($missed[$i+2].Trim() -split '\s+')[0] -ne $id) {
            throw "Unexpected record order or missing record $id in $name"
        }
    }

    # The 11 counts in the bxb -l Sum row follow WFDB app/sumstats.c, case 1.
    $sum = ($report -match '^Sum\s') -split '\s+'
    $gross = ($report -match '^Gross\s') -split '\s+'
    if ($sum.Count -ne 12 -or $gross.Count -ne 6) { throw "Unexpected format in $name" }
    $tp = [int]$sum[1] + $sum[2] + $sum[3] + $sum[5] + $sum[6] + $sum[7]
    $fp = [int]$sum[4] + $sum[8]
    $fn = [int]$sum[9] + $sum[10] + $sum[11]
    if ([math]::Abs(100*$tp/($tp+$fn) - [double]$gross[1]) -gt 0.00501 -or
        [math]::Abs(100*$tp/($tp+$fp) - [double]$gross[2]) -gt 0.00501) {
        throw "Counts do not agree with sumstats for $name"
    }
    $report + '' + $missed | Set-Content "$work/$name.txt" -Encoding ASCII
    [pscustomobject]@{
        Protocol = $protocol; Dataset = $dataset; Variant = $variant; Records = $records.Count
        TP = $tp; FP = $fp; FN = $fn; Se = $gross[1]; Pplus = $gross[2]
    }
}

$previous = $env:WFDB
Push-Location $PSScriptRoot
try {
    $work = 'output/wfdb-' + [guid]::NewGuid().ToString('N')
    New-Item -ItemType Directory -Path $work | Out-Null
    $rows = foreach ($protocol in 'default','full') {
        foreach ($dataset in $datasets.Keys) {
            foreach ($variant in 'baseline','improved') {
                Write-Host "WFDB $protocol / $dataset / $variant"
                Invoke-QrsComparison $dataset $variant $protocol
            }
        }
    }
    $results = 'results/wfdb'
    New-Item -ItemType Directory -Force -Path $results | Out-Null
    foreach ($row in $rows) {
        $file = "$($row.Protocol)-$($row.Dataset)-$($row.Variant).txt"
        Copy-Item -LiteralPath "$work/$file" -Destination $results -Force
    }
    $rows | Export-Csv "$results/summary.csv" -NoTypeInformation -Encoding ASCII
    $rows | Format-Table -AutoSize
    Write-Host "Reports in $results. Raw bxb tables in $work."
}
finally {
    $env:WFDB = $previous
    Pop-Location
}
