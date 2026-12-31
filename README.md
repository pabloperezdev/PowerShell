# PowerShell utilities

Utilitários PowerShell para automação e operação no Windows, escritos para uso real e leitura fácil.

## Compare-DirsByHash

Compara arquivos entre dois diretórios por hash (MD5 ou SHA256), com saída colorida no terminal e relatórios opcionais em CSV e HTML.

Casos de uso: validar cópias e backups, conferir migração de arquivos entre servidores e auditar divergências entre ambientes.

```powershell
.\Compare-DirsByHash\Compare-DirsByHash.ps1 -DirA "C:\Dados\DiretorioA" -DirB "C:\Dados\DiretorioB" -Recursive -UseSha256 -ReportCsv ".\saida.csv" -ReportHtml ".\comparacao.html"
```

| Parâmetro | Descrição |
|---|---|
| `-DirA`, `-DirB` | Diretórios comparados (obrigatórios) |
| `-Recursive` | Compara mantendo caminhos relativos |
| `-UseSha256` | Usa SHA256 em vez de MD5 (recomendado) |
| `-ReportCsv` | Caminho do relatório CSV |
| `-ReportHtml` | Caminho do relatório HTML |

Status possíveis: `Equal`, `Different`, `OnlyInA`, `OnlyInB` e `Error`.

## Testes

Testes Pester em `Compare-DirsByHash/Compare-DirsByHash.Tests.ps1`:

```powershell
Install-Module Pester -Scope CurrentUser
Invoke-Pester .\Compare-DirsByHash\Compare-DirsByHash.Tests.ps1
```

## Autor

Pablo Perez — automação de processos e IA aplicada. Projeto principal: [process-automation-ai-agent](https://github.com/pabloperezdev/process-automation-ai-agent).
