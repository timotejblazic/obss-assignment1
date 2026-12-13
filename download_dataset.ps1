$base = "https://lbcsi.fri.uni-lj.si/ltstdb"

$records = (Invoke-RestMethod "$base/RECORDS") -split "\s+"

New-Item -ItemType Directory -Force -Path "data"

foreach ($record in $records) {
    if ($record) {
        foreach ($ext in @("dat", "hea", "atr")) {
            $file = "$record.$ext"
            curl.exe -fL "$base/ltstdb/$file" -o "data/$file"
        }
    }
}