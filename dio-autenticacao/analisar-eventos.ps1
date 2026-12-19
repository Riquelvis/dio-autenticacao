$eventos = Import-Csv -LiteralPath (Join-Path $PSScriptRoot 'eventos.csv')
$falhas = $eventos | Where-Object resultado -eq 'falha'
$limiar = 3

$alertas = @(
    $falhas |
        Where-Object { $_.servico -in 'FTP', 'Web' } |
        Group-Object -Property servico, conta |
        Where-Object Count -ge $limiar |
        ForEach-Object {
            $amostra = $_.Group[0]
            [pscustomobject]@{
                Servico = $amostra.servico
                Agrupamento = "conta $($amostra.conta)"
                Falhas = $_.Count
                ContasDistintas = 1
            }
        }

    $falhas |
        Where-Object servico -eq 'SMB' |
        Group-Object -Property origem |
        ForEach-Object {
            $contas = @($_.Group | Select-Object -ExpandProperty conta -Unique)
            if ($contas.Count -ge $limiar) {
                [pscustomobject]@{
                    Servico = 'SMB'
                    Agrupamento = "origem $($_.Name)"
                    Falhas = $_.Count
                    ContasDistintas = $contas.Count
                }
            }
        }
)

$alertas | Sort-Object Servico, Agrupamento
