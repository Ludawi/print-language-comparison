param(
    [Parameter(Mandatory)][string]$PrinterIp,
    [string[]]$Files = @(
        "$PSScriptRoot\labels\zebra_300dpi.zpl",
        "$PSScriptRoot\labels\intermec_150dpi.ipl",
        "$PSScriptRoot\labels\intermec_300dpi.ipl"
    ),
    [int]$Port = 9100
)

function Get-LabelBytes {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "File not found: $Path"
    }

    if ([IO.Path]::GetExtension($Path).ToLower() -eq ".ipl") {
        #  for ipl --> replace tokens with control characters, remove line breaks
        $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::ASCII)
        $text = $text -replace "[\r\n]+", ""
        $text = $text.Replace("<STX>", [string][char]2).
                      Replace("<ETX>", [string][char]3).
                      Replace("<ETB>", [string][char]23)
        return [Text.Encoding]::ASCII.GetBytes($text)
    }

    return [IO.File]::ReadAllBytes($Path)
}

function Send-RawBytes {
    param([string]$Ip, [int]$Port, [byte[]]$Bytes)

    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect($Ip, $Port)
        $stream = $client.GetStream()
        $stream.Write($Bytes, 0, $Bytes.Length)
        $stream.Flush()
    }
    finally {
        $client.Close()
    }
}

foreach ($file in $Files) {
    try {
        $bytes = Get-LabelBytes -Path $file
        Send-RawBytes -Ip $PrinterIp -Port $Port -Bytes $bytes
        Write-Host "OK   $(Split-Path $file -Leaf): $($bytes.Length) bytes -> ${PrinterIp}:$Port"
    }
    catch {
        Write-Host "FAIL $(Split-Path $file -Leaf): $($_.Exception.Message)" -ForegroundColor Red
    }
}
