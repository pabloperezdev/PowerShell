<#
.SYNOPSIS
    Compara arquivos entre dois diretórios usando checksum MD5.

.DESCRIPTION
    Procura arquivos com o mesmo nome (mesmo relative name se usar -Recursive) em $DirA e $DirB,
    calcula Get-FileHash -Algorithm MD5 para cada arquivo e informa se os hashes são iguais,
    diferentes, ou se o arquivo existe apenas em um dos diretórios.
    
.PARAMETER DirA
    Primeiro diretório.

.PARAMETER DirB
    Segundo diretório.

.PARAMETER Recursive
    Se present, procura recursivamente mantendo paths relativos para comparação.

.PARAMETER ReportCsv
    Caminho para salvar relatório CSV com os resultados.

.PARAMETER UseSha256
    Se presente, usa SHA256 ao invés de MD5 (recomendado para maior segurança).

.EXAMPLE
    .\Compare-DirsByHash.ps1 -DirA "C:\A" -DirB "C:\B" -Recursive -ReportCsv "C:\temp\relatorio.csv"

    Usar SHA256 em vez de MD5 (recomendado se você quer resistência a colisões):
    .\Compare-DirsByHash.ps1 -DirA "C:\Dados\DiretorioA" -DirB "C:\Dados\DiretorioB" -Recursive -UseSha256 -ReportCsv ".\saida.csv" 

    Com relatório HTML colorido
    .\Compare-DirsByHash.ps1 -DirA "C:\Dados\DiretorioA" -DirB "C:\Dados\DiretorioB" -Recursive -ReportHtml ".\comparacao.html"

#>


<#
.DESCRIPTION
    Compara arquivos entre dois diretórios por hash (MD5 ou SHA256)
    Mostra saída colorida no terminal e gera relatório HTML com destaque visual.
#>

param(
    [Parameter(Mandatory=$true)] [string]$DirA,
    [Parameter(Mandatory=$true)] [string]$DirB,
    [switch]$Recursive,
    [string]$ReportCsv,
    [string]$ReportHtml,
    [switch]$UseSha256
)

# --- Validação ---
if (-not (Test-Path $DirA -PathType Container)) { Write-Error "DirA não existe: $DirA"; exit 2 }
if (-not (Test-Path $DirB -PathType Container)) { Write-Error "DirB não existe: $DirB"; exit 2 }

$algo = if ($UseSha256) { 'SHA256' } else { 'MD5' }
Write-Host "Comparando:`n  A: $DirA`n  B: $DirB`nAlgoritmo: $algo" -ForegroundColor Cyan

# --- Obter arquivos ---
$filesA = Get-ChildItem -Path $DirA -File -Recurse:($Recursive.IsPresent)
$filesB = Get-ChildItem -Path $DirB -File -Recurse:($Recursive.IsPresent)

function Get-Key($base, [System.IO.FileInfo]$f) {
    if ($Recursive) {
        return ($f.FullName.Substring($base.TrimEnd('\').Length).TrimStart('\')).ToLowerInvariant()
    } else {
        return $f.Name.ToLowerInvariant()
    }
}

$mapA = @{}
foreach ($f in $filesA) { $mapA[(Get-Key $DirA $f)] = $f }
$mapB = @{}
foreach ($f in $filesB) { $mapB[(Get-Key $DirB $f)] = $f }

$allKeys = ($mapA.Keys + $mapB.Keys) | Sort-Object -Unique
$results = [System.Collections.Generic.List[psobject]]::new()

foreach ($k in $allKeys) {
    $obj = [PSCustomObject]@{
        Key        = $k
        FileName   = [System.IO.Path]::GetFileName($k)
        PathA      = $null; PathB      = $null
        HashA      = $null; HashB      = $null
        SizeA      = $null; SizeB      = $null
        LastWriteA = $null; LastWriteB = $null
        Status     = $null; Error      = $null
    }

    try {
        if ($mapA[$k]) {
            $fA = $mapA[$k]
            $obj.PathA = $fA.FullName
            $obj.SizeA = $fA.Length
            $obj.LastWriteA = $fA.LastWriteTime
            $obj.HashA = (Get-FileHash -Path $fA.FullName -Algorithm $algo).Hash
        }
        if ($mapB[$k]) {
            $fB = $mapB[$k]
            $obj.PathB = $fB.FullName
            $obj.SizeB = $fB.Length
            $obj.LastWriteB = $fB.LastWriteTime
            $obj.HashB = (Get-FileHash -Path $fB.FullName -Algorithm $algo).Hash
        }

        if ($mapA[$k] -and -not $mapB[$k]) {
            $obj.Status = 'OnlyInA'
        } elseif ($mapB[$k] -and -not $mapA[$k]) {
            $obj.Status = 'OnlyInB'
        } elseif ($obj.HashA -eq $obj.HashB) {
            $obj.Status = 'Equal'
        } else {
            $obj.Status = 'Different'
        }
    } catch {
        $obj.Status = 'Error'
        $obj.Error = $_.Exception.Message
    }

    $results.Add($obj)
}

# --- Estatísticas ---
$tot = $results.Count
$equal = ($results | ? Status -eq 'Equal').Count
$diff  = ($results | ? Status -eq 'Different').Count
$onlyA = ($results | ? Status -eq 'OnlyInA').Count
$onlyB = ($results | ? Status -eq 'OnlyInB').Count
$err   = ($results | ? Status -eq 'Error').Count

Write-Host "`nResultado: total=$tot, iguais=$equal, diferentes=$diff, somenteA=$onlyA, somenteB=$onlyB, erros=$err`n" -ForegroundColor Green

# --- Saída colorida no terminal ---
foreach ($r in $results) {
    switch ($r.Status) {
        'Equal'     { $color = 'Green';   $sym = '= IGUAL' }
        'Different' { $color = 'Red';     $sym = '≠ DIFERENTE' }
        'OnlyInA'   { $color = 'Yellow';  $sym = '↩ Somente em A' }
        'OnlyInB'   { $color = 'Yellow';  $sym = '↪ Somente em B' }
        'Error'     { $color = 'Magenta'; $sym = '⚠ ERRO' }
    }
    Write-Host ("{0,-35} {1,-15} {2,8} {3,8} {4,22} {5,22}" -f `
        $r.FileName, $sym, $r.SizeA, $r.SizeB, $r.LastWriteA, $r.LastWriteB) -ForegroundColor $color
}

# --- Export CSV ---
if ($ReportCsv) {
    $results | Export-Csv -NoTypeInformation -Encoding UTF8 -Path $ReportCsv
    Write-Host "`nRelatório CSV salvo: $ReportCsv" -ForegroundColor Yellow
}

# --- Export HTML colorido ---
if ($ReportHtml) {
    $htmlRows = foreach ($r in $results) {
        $bg = switch ($r.Status) {
            'Equal'     { '#d4edda' }       # verde claro
            'Different' { '#f8d7da' }       # vermelho claro
            'OnlyInA'   { '#fff3cd' }       # amarelo claro
            'OnlyInB'   { '#fff3cd' }
            'Error'     { '#f5c6cb' }
        }
        "<tr style='background-color:$bg'>"
            <td>$([System.Net.WebUtility]::HtmlEncode([string]$r.FileName))</td>
            <td>$([System.Net.WebUtility]::HtmlEncode([string]$r.Status))</td>
            <td>$($r.SizeA)</td>
            <td>$($r.SizeB)</td>
            <td>$($r.LastWriteA)</td>
            <td>$($r.LastWriteB)</td>
            <td>$([System.Net.WebUtility]::HtmlEncode([string]$r.PathA))</td>
            <td>$([System.Net.WebUtility]::HtmlEncode([string]$r.PathB))</td>
        </tr>"
    }

    $html = @"
<html>
<head>
<meta charset='UTF-8'>
<title>Relatório de Comparação de Arquivos</title>
<style>
body { font-family: Consolas, monospace; margin: 20px; background: #f7f7f7; }
table { border-collapse: collapse; width: 100%; }
th, td { border: 1px solid #ccc; padding: 6px 10px; text-align: left; }
th { background-color: #343a40; color: white; }
h2 { color: #333; }
</style>
</head>
<body>
<h2>Relatório de Comparação de Arquivos</h2>
<p><b>Diretório A:</b> $([System.Net.WebUtility]::HtmlEncode($DirA))<br><b>Diretório B:</b> $([System.Net.WebUtility]::HtmlEncode($DirB))<br><b>Algoritmo:</b> $algo</p>
<table>
<tr><th>Arquivo</th><th>Status</th><th>TamanhoA</th><th>TamanhoB</th>
<th>ModificadoA</th><th>ModificadoB</th><th>PathA</th><th>PathB</th></tr>
$htmlRows
</table>
<p>Total: $tot | Iguais: $equal | Diferentes: $diff | Somente A: $onlyA | Somente B: $onlyB | Erros: $err</p>
</body></html>
"@

    $html | Out-File -FilePath $ReportHtml -Encoding UTF8
    Write-Host "Relatório HTML salvo: $ReportHtml" -ForegroundColor Yellow
}

exit 0
