BeforeAll {
    $script:ScriptPath = Join-Path $PSScriptRoot 'Compare-DirsByHash.ps1'
    $script:DirA = Join-Path $TestDrive 'A'
    $script:DirB = Join-Path $TestDrive 'B'
    New-Item -ItemType Directory -Path $script:DirA, $script:DirB | Out-Null
    Set-Content (Join-Path $script:DirA 'igual.txt') 'mesmo conteudo'
    Set-Content (Join-Path $script:DirB 'igual.txt') 'mesmo conteudo'
    Set-Content (Join-Path $script:DirA 'diferente.txt') 'versao A'
    Set-Content (Join-Path $script:DirB 'diferente.txt') 'versao B'
    Set-Content (Join-Path $script:DirA 'so-a.txt') 'apenas A'
}

Describe 'Compare-DirsByHash' {
    It 'classifica iguais, diferentes e exclusivos no CSV' {
        $csv = Join-Path $TestDrive 'saida.csv'
        & $script:ScriptPath -DirA $script:DirA -DirB $script:DirB -UseSha256 -ReportCsv $csv
        $rows = Import-Csv $csv
        ($rows | Where-Object FileName -eq 'igual.txt').Status | Should -Be 'Equal'
        ($rows | Where-Object FileName -eq 'diferente.txt').Status | Should -Be 'Different'
        ($rows | Where-Object FileName -eq 'so-a.txt').Status | Should -Be 'OnlyInA'
    }

    It 'gera relatório HTML' {
        $html = Join-Path $TestDrive 'saida.html'
        & $script:ScriptPath -DirA $script:DirA -DirB $script:DirB -ReportHtml $html
        Test-Path $html | Should -BeTrue
        Get-Content $html -Raw | Should -Match 'Relatório de Comparação'
    }
}
